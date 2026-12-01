extends Node3D
## 旅店客人：入场 → 入座点单 → 等餐/吃饭 → 付钱离场 / 等太久生气离开。

var main
var sim
var table
var order_id := "soup"
var guest_name := "旅人"
var state := "walk_in"          # walk_in / ordering / eating / leaving
var patience := 42.0
var patience_max := 42.0
var eat_timer := 6.0
var pay_amount := 0
var seat_pos := Vector3.ZERO
var exit_pos := Vector3.ZERO
var speed := 2.15
var model: Node3D
var ap: AnimationPlayer
var _current_anim := ""
var _walk_phase := 0.0
var _variant := 0
var _shadow: MeshInstance3D
var _sit_timer := 0.0


func setup(p_main, p_table, spawn_pos: Vector3, p_order: String, variant: int) -> void:
	main = p_main
	sim = main.sim
	table = p_table
	order_id = p_order
	_variant = variant
	guest_name = ["旅人", "行商", "吟游诗人"][variant % 3]
	patience = 44.0
	patience_max = patience
	position = spawn_pos
	exit_pos = spawn_pos
	seat_pos = table.chair_position()
	add_to_group("guest")
	_build_model()


func _build_model() -> void:
	var kinds := ["knight", "mage", "bard"]
	var tints := [Color(1.0, 0.95, 0.9), Color(0.92, 0.94, 1.0), Color(0.94, 0.98, 0.92)]
	model = InnAssets.make_character(kinds[_variant % 3], tints[_variant % 3])
	model.position = Vector3.ZERO
	add_child(model)
	ap = InnAssets.find_animation_player(model)
	_shadow = InnMesh.blob_shadow(0.46)
	_shadow.position.y = 0.006
	add_child(_shadow)
	_face_towards(seat_pos)
	_play("Walking_A")


func _play(anim: String, one_shot := false) -> void:
	if ap == null:
		return
	if _current_anim == anim and not one_shot:
		return
	if InnAssets.play(ap, anim, 1.0, one_shot):
		_current_anim = anim


func tick(dt: float) -> void:
	if _sit_timer > 0.0:
		_sit_timer -= dt
		if _sit_timer <= 0.0:
			if state == "ordering":
				_play("Sit_Chair_Idle")
			elif state == "leaving":
				_play("Walking_A")
	match state:
		"walk_in":
			_walk_to(seat_pos, dt)
			if position.distance_to(seat_pos) < 0.1:
				position = seat_pos
				_face_towards(table.face_point())
				state = "ordering"
				_sit_timer = 0.28
				_play("Sit_Chair_Down", true)
		"ordering":
			if _sit_timer <= 0.0:
				patience -= dt
				if patience <= 0.0:
					_leave_angry()
		"eating":
			eat_timer -= dt
			if eat_timer <= 0.0:
				_finish_meal()
		"leaving":
			if _sit_timer <= 0.0:
				_walk_to(exit_pos, dt)
				if position.distance_to(exit_pos) < 0.15:
					main.on_guest_gone(self)
					queue_free()


func _walk_to(target: Vector3, dt: float) -> void:
	var to := target - position
	to.y = 0.0
	var dist := to.length()
	if dist > 0.01:
		var dir := to / dist
		position += dir * minf(speed * dt, dist)
		_face_towards(target)
		_walk_phase += dt
		if model != null:
			model.position.y = absf(sin(_walk_phase * 7.0)) * 0.025
		_play("Walking_A")


func _face_towards(p: Vector3) -> void:
	var to := p - position
	to.y = 0.0
	if to.length_squared() > 0.0001:
		rotation.y = atan2(to.x, to.z)


func serve() -> void:
	if state != "ordering":
		return
	state = "eating"
	eat_timer = 6.0
	_play("Sit_Chair_Idle")
	if model != null:
		model.position.y = 0.0


func _finish_meal() -> void:
	var price := int(InnSim.RECIPES[order_id]["price"])
	var tip: int = sim.tip_for(price)
	pay_amount = price + tip
	sim.pay(pay_amount)
	sim.guest_served()
	main.on_guest_paid(self, price, tip)
	table.on_guest_left(true)
	state = "leaving"
	_sit_timer = 0.26
	_play("Sit_Chair_StandUp", true)
	if model != null:
		model.position.y = 0.0


func _leave_angry() -> void:
	sim.guest_unhappy()
	main.on_guest_angry(self)
	table.on_guest_left(false)
	state = "leaving"
	_sit_timer = 0.26
	_play("Sit_Chair_StandUp", true)
	if model != null:
		model.position.y = 0.0


func end_of_day() -> void:
	## 打烊：正在吃饭的客人结账；还在等的客人直接离开（不扣心情）。
	if state == "eating":
		var price := int(InnSim.RECIPES[order_id]["price"])
		var tip: int = sim.tip_for(price)
		sim.pay(price + tip)
		sim.guest_served()
		main.on_guest_paid(self, price, tip)
		table.on_guest_left(true)
	else:
		table.on_guest_left(false)
	state = "leaving"


func is_waiting() -> bool:
	return state == "ordering"


func get_bubble_data() -> Dictionary:
	if state != "ordering":
		return {"visible": false}
	return {
		"visible": true,
		"dispatch": order_id,
		"dish_name": String(InnSim.RECIPES[order_id]["name"]),
		"color": InnSim.RECIPES[order_id]["color"],
		"patience": clampf(patience / patience_max, 0.0, 1.0),
		"guest_name": guest_name,
	}


func get_head_position() -> Vector3:
	return global_position + Vector3(0, 1.5, 0)
