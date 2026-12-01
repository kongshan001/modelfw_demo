extends CharacterBody3D
## 玩家：屏幕相对移动 / Shift 冲刺 / E 互动 / 按住左键瞄准水面射鱼 / F 进食。
## 角色模型用 CC0 KayKit Rogue（失败时回退程序化小人）。

const WALK_SPEED := 3.6
const RUN_SPEED := 6.0
const ACCEL := 20.0
const BOT_SPEED := 4.2
const INTERACT_RANGE := 1.95
const ARENA_RADIUS := 6.45

var main
var sim
var model: Node3D
var ap: AnimationPlayer
var shadow: MeshInstance3D
var aim_ring: MeshInstance3D
var aim_mat: StandardMaterial3D
var carry_root: Node3D
var carry_food: MeshInstance3D

var aiming := false
var aim_point := Vector3.ZERO
var aim_valid := false
var shoot_cooldown := 0.0
var nearest = null
var _scan_timer := 0.0
var _current_anim := ""
var _anim_lock := 0.0
var _walk_phase := 0.0
var _dust_timer := 0.0

var bot_active := false
var bot_target := Vector3.ZERO
var bot_has_target := false


func setup(p_main) -> void:
	main = p_main
	sim = main.sim
	name = "Player"
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.0
	shape.shape = capsule
	shape.position.y = 0.5
	add_child(shape)
	collision_layer = 2
	collision_mask = 1

	model = InnAssets.make_character("player", Color(1.0, 0.96, 0.88))
	add_child(model)
	ap = InnAssets.find_animation_player(model)
	shadow = InnMesh.blob_shadow(0.46)
	shadow.position.y = 0.006
	add_child(shadow)

	aim_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.38
	torus.outer_radius = 0.5
	aim_ring.mesh = torus
	aim_ring.rotation_degrees.x = -90
	aim_mat = InnMesh.glow_material(Color(0.7, 1.0, 0.85, 0.9), 0.9)
	aim_ring.material_override = aim_mat
	aim_ring.visible = false
	aim_ring.position.y = 0.03
	add_child(aim_ring)

	carry_root = Node3D.new()
	carry_root.name = "Carry"
	carry_root.position = Vector3(0.3, 0.74, 0.28)
	add_child(carry_root)
	var st := InnMesh.builder()
	InnMesh.add_cyl(st, Vector3.ZERO, 0.15, 0.02, Color("#efe3c4"), 10, 7)
	var plate := InnMesh.mesh_flat(InnMesh.finish(st), "Plate")
	carry_root.add_child(plate)
	var fst := InnMesh.builder()
	InnMesh.add_box(fst, Vector3(0, 0.05, 0), Vector3(0.15, 0.07, 0.15), Color("#e39a52"), 6)
	carry_food = InnMesh.mesh_flat(InnMesh.finish(fst), "Food")
	carry_root.add_child(carry_food)
	carry_root.visible = false
	_play_anim("Idle")


func reset(pos: Vector3) -> void:
	position = pos
	velocity = Vector3.ZERO
	rotation.y = PI * 0.75
	aiming = false
	aim_ring.visible = false
	bot_active = false
	bot_has_target = false
	_current_anim = ""
	_play_anim("Idle")


func _process(dt: float) -> void:
	if main == null:
		return
	shoot_cooldown = maxf(0.0, shoot_cooldown - dt)
	_anim_lock = maxf(0.0, _anim_lock - dt)
	carry_root.visible = sim.total_dishes() > 0
	if sim.total_dishes() > 0:
		var col := Color("#e39a52")
		if sim.dish_count("fish") > 0:
			col = Color("#5fb6c9")
		elif sim.dish_count("platter") > 0:
			col = Color("#d96b6b")
		carry_food.material_override = InnMesh.flat_material(col)
	# 瞄准圈
	if aiming and main.sim.state == "playing":
		_update_aim_point()
		aim_ring.visible = true
		aim_ring.position = aim_point + Vector3(0, 0.03, 0)
		aim_mat.albedo_color = Color(0.7, 1.0, 0.85, 0.9) if aim_valid else Color(1.0, 0.55, 0.45, 0.8)
		var s := 1.0 + sin(Time.get_ticks_msec() * 0.008) * 0.08
		aim_ring.scale = Vector3(s, 1.0, s)
	else:
		aim_ring.visible = false
	_scan_timer -= dt
	if _scan_timer <= 0.0:
		_scan_timer = 0.12
		_scan_interactables()


func _update_aim_point() -> void:
	var cam: Camera3D = main.camera
	if cam == null:
		aim_valid = false
		return
	var mouse := get_viewport().get_mouse_position()
	var origin := cam.project_ray_origin(mouse)
	var dir := cam.project_ray_normal(mouse)
	if absf(dir.y) < 0.001:
		aim_valid = false
		return
	var t := (0.0 - origin.y) / dir.y
	var point := origin + dir * t
	var from_player := Vector3(point.x - position.x, 0, point.z - position.z)
	if from_player.length() > 8.0:
		point = position + from_player.normalized() * 8.0
		point.y = 0.0
	aim_point = point
	var radius := Vector2(point.x, point.z).length()
	aim_valid = radius >= 7.0 and Vector2(position.x, position.z).length() >= 4.4


func _scan_interactables() -> void:
	nearest = null
	var best := INTERACT_RANGE
	for node in get_tree().get_nodes_in_group("interactable"):
		if node is Node3D and node.has_method("get_prompt"):
			var d := global_position.distance_to(node.global_position)
			if d < best and String(node.get_prompt()) != "":
				best = d
				nearest = node


func get_prompt_target():
	return nearest


func _physics_process(dt: float) -> void:
	if main == null:
		return
	if main.sim.state != "playing":
		velocity = Vector3.ZERO
		if not aiming:
			_play_anim("Idle")
		return
	var dir := Vector3.ZERO
	var sprinting := false
	if bot_active:
		if bot_has_target:
			var to := bot_target - position
			to.y = 0.0
			if to.length() > 0.08:
				dir = to.normalized()
				_face_dir(dir)
			else:
				bot_has_target = false
		velocity = velocity.move_toward(dir * BOT_SPEED, ACCEL * dt)
		sim.update_energy(dt, false)
	else:
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if input.length() > 0.05:
			var fwd: Vector3 = main.camera_flat_forward()
			var right: Vector3 = main.camera_flat_right()
			dir = (right * input.x + fwd * (-input.y)).normalized()
			_face_dir(dir)
			if aiming:
				_face_dir(Vector3(aim_point.x - position.x, 0, aim_point.z - position.z))
		sprinting = Input.is_action_pressed("sprint") and dir.length() > 0.1 and sim.energy > 2.0
		var target_speed := RUN_SPEED if sprinting else WALK_SPEED
		velocity = velocity.move_toward(dir * target_speed, ACCEL * dt)
		sim.update_energy(dt, sprinting and dir.length() > 0.1)
		if sprinting and dir.length() > 0.1:
			_dust_timer -= dt
			if _dust_timer <= 0.0:
				_dust_timer = 0.11
				main.vfx.dust(position + Vector3(0, 0.05, 0))
	move_and_slide()
	var r := Vector2(position.x, position.z).length()
	if r > ARENA_RADIUS:
		position = Vector3(position.x / r * ARENA_RADIUS, position.y, position.z / r * ARENA_RADIUS)
	_update_animation(dt, sprinting)


func _face_dir(dir: Vector3) -> void:
	if dir.length_squared() < 0.001:
		return
	var target_yaw := atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, 0.22)


func _update_animation(dt: float, sprinting: bool) -> void:
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if model != null:
		if hspeed > 0.4:
			_walk_phase += dt * hspeed * 0.55
			model.position.y = absf(sin(_walk_phase * 4.0)) * 0.035
		else:
			model.position.y = 0.0
	if _anim_lock > 0.0:
		return
	if aiming:
		_play_anim("1H_Ranged_Aiming")
	elif hspeed > 4.3:
		_play_anim("Running_A", false, 1.25)
		if ap != null:
			ap.speed_scale = 1.25
	elif hspeed > 0.35:
		_play_anim("Walking_A")
		if ap != null:
			ap.speed_scale = clampf(hspeed / WALK_SPEED, 0.8, 1.3)
	else:
		_play_anim("Idle")


func _play_anim(anim: String, one_shot := false, _speed := 1.0) -> void:
	if ap == null:
		return
	if _current_anim == anim and not one_shot:
		return
	if InnAssets.play(ap, anim, 1.0, one_shot):
		_current_anim = anim


func _unhandled_input(event: InputEvent) -> void:
	if main == null or main.ui == null or main.ui.is_modal_open():
		return
	if main.sim.state != "playing":
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			aiming = true
			_update_aim_point()
		else:
			if aiming:
				aiming = false
				_fire_arrow()
	elif event.is_action_pressed("interact"):
		interact_now()
	elif event.is_action_pressed("eat"):
		eat_now()


func interact_now() -> bool:
	if nearest == null or not is_instance_valid(nearest):
		return false
	if not nearest.is_available():
		var p := String(nearest.get_prompt())
		if p != "":
			main.ui.toast(p)
		return false
	nearest.interact(self)
	return true


func interact_with(node) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	if node.is_available():
		node.interact(self)
		return true
	return false


func eat_now() -> String:
	var dish: String = sim.eat_best()
	if dish == "":
		main.ui.toast("还没有做好的菜，先去灶台烹饪")
		return ""
	var eaten: Dictionary = InnSim.RECIPES[dish]
	main.vfx.popup(position + Vector3(0, 1.3, 0), "饱食 +%d" % int(eaten["hunger"]), Color("#ffe6a0"))
	main.vfx.burst(position + Vector3(0, 0.7, 0), Color("#f2d06a"), 10)
	main.ui.toast("吃了一份%s" % eaten["name"])
	return dish


func _fire_arrow() -> void:
	if shoot_cooldown > 0.0:
		return
	if not aim_valid:
		main.ui.toast("要站在湖边，瞄准水面")
		return
	shoot_cooldown = 1.1
	_anim_lock = 0.45
	_play_anim("1H_Ranged_Shoot", true)
	main.vfx.arrow(global_position + Vector3(0, 0.8, 0), aim_point)
	get_tree().create_timer(0.24).timeout.connect(func() -> void:
		if is_instance_valid(main) and main != null:
			main.resolve_arrow(aim_point)
	)


func bot_move_to(target: Vector3) -> void:
	bot_active = true
	bot_target = target
	bot_has_target = true


func bot_stop() -> void:
	bot_has_target = false


func bot_arrived() -> bool:
	return position.distance_to(bot_target) < 0.55


func bot_shoot_at(target: Vector3) -> void:
	if shoot_cooldown > 0.0:
		return
	shoot_cooldown = 0.9
	_anim_lock = 0.4
	_play_anim("1H_Ranged_Shoot", true)
	main.vfx.arrow(global_position + Vector3(0, 0.8, 0), target)
	get_tree().create_timer(0.2).timeout.connect(func() -> void:
		if main != null:
			main.resolve_arrow(target)
	)
