class_name TDTower
extends Node3D

# 圆台塔：自动索敌 + 三种索敌策略；四类攻击（弩箭/炮弹/链雷/霜爆）。
# 索敌实现参考 godot-legion-td/scripts/legion_tower.gd 的「按核心距离打分」，本作改为策略枚举。

const D := preload("res://scripts/td_data.gd")
const Art := preload("res://scripts/td_art.gd")

const TARGET_MODES: Array[String] = ["first", "closest", "strongest"]
const TARGET_LABELS := {"first": "最前", "closest": "最近", "strongest": "最强"}

var game: Node
var world: Node3D
var pad_index := 0
var kind := "archer"
var level := 1
var cooldown := 0.0
var target: Node3D = null
var targeting := "first"
var total_spent := 0
var selected := false
var total_damage := 0.0
var kills := 0
var _rig: Node3D
var _head: Node3D
var _recoil := 0.0
var _time := 0.0
var _flash := 0.0


func setup(game_ref: Node, world_ref: Node3D, pad_idx: int, kind_id: String) -> void:
	game = game_ref
	world = world_ref
	pad_index = pad_idx
	kind = kind_id
	level = 1
	targeting = "first"
	total_spent = int(D.tower_def(kind)["cost"])
	position = world.pad_world_pos(pad_idx)
	_rebuild()
	set_process(false)


func _rebuild() -> void:
	if _rig != null:
		_rig.queue_free()
	_rig = Art.build_tower(kind, level)
	_rig.scale = Vector3.ONE * 1.22
	add_child(_rig)
	_head = _rig.get_meta("head") as Node3D


func effective_damage() -> float:
	return D.tower_damage(kind, level)


func effective_range() -> float:
	return D.tower_range(kind, level)


func effective_interval() -> float:
	return D.tower_interval(kind, level)


func effective_aoe() -> float:
	return D.tower_aoe(kind, level)


func effective_slow() -> float:
	return D.tower_slow(kind, level)


func effective_chain() -> int:
	return D.tower_chain(kind, level)


func upgrade_cost() -> int:
	if level >= D.TOWER_MAX_LEVEL:
		return -1
	return D.tower_upgrade_cost(kind, level)


func upgrade() -> bool:
	if level >= D.TOWER_MAX_LEVEL:
		return false
	var cost := upgrade_cost()
	if cost < 0 or not game.spend_gold(cost):
		return false
	total_spent += cost
	level += 1
	_rebuild()
	game.fx_build(get_muzzle_position(), D.tower_def(kind)["accent"])
	game.shake(0.08)
	return true


func sell_value() -> int:
	return int(round(float(total_spent) * D.TOWER_SELL_RATE))


func set_selected(v: bool) -> void:
	selected = v


func cycle_targeting() -> String:
	var idx := TARGET_MODES.find(targeting)
	targeting = TARGET_MODES[(idx + 1) % TARGET_MODES.size()]
	return targeting


func get_muzzle_position() -> Vector3:
	if _head == null:
		return global_position + Vector3(0, 1.8, 0)
	var off := Vector3.ZERO
	match kind:
		"archer":
			off = Vector3(0, 0, -1.35)
		"cannon":
			off = Vector3(0, 0.1, -1.75)
		"storm":
			off = Vector3(0, 0.2, 0)
		"frost":
			off = Vector3(0, 0.3, 0)
	return _head.to_global(off)


func tick(dt: float) -> void:
	_time += dt
	if cooldown > 0.0:
		cooldown -= dt
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - dt)
	if _recoil > 0.0:
		_recoil = maxf(0.0, _recoil - dt)
	if _head != null:
		var recoil_off := 0.12 * (_recoil / 0.1) if _recoil > 0.0 else 0.0
		_head.position.z = recoil_off
	if target != null and (not is_instance_valid(target) or not target.is_alive()):
		target = null
	if target != null:
		var to: Vector3 = target.global_position - global_position
		if Vector2(to.x, to.z).length() > effective_range():
			target = null
	if target == null:
		target = acquire()
	if target == null:
		return
	if _head != null:
		var to: Vector3 = target.global_position - global_position
		var want := atan2(-to.x, -to.z)
		_head.rotation.y = lerp_angle(_head.rotation.y, want, clampf(dt * 9.0, 0.0, 1.0))
	if cooldown <= 0.0:
		_fire(target)


func acquire() -> Node3D:
	var best: Node3D = null
	var best_score := -1e20
	var r := effective_range()
	var enemies: Array = game.enemies
	for e in enemies:
		if e == null or not is_instance_valid(e) or not e.is_alive():
			continue
		var to: Vector3 = e.global_position - global_position
		var d := Vector2(to.x, to.z).length()
		if d > r:
			continue
		var score := 0.0
		match targeting:
			"first":
				score = e.dist
			"closest":
				score = -d
			"strongest":
				score = e.hp
			_:
				score = e.dist
		if score > best_score:
			best_score = score
			best = e
	return best


func _fire(t: Node3D) -> void:
	cooldown = effective_interval()
	_flash = 0.14
	_recoil = 0.1
	var def: Dictionary = D.tower_def(kind)
	var accent: Color = def["accent"]
	match kind:
		"archer":
			game.fire_projectile("arrow", get_muzzle_position(), t, effective_damage(), accent, 0.0, self)
		"cannon":
			game.fire_projectile("shell", get_muzzle_position(), t, effective_damage(), accent, effective_aoe(), self)
		"storm":
			game.cast_chain(self, t, effective_damage(), effective_chain(), float(def.get("chain_range", 4.2)), accent)
		"frost":
			game.cast_frost(self, t, effective_damage(), effective_aoe(), effective_slow(), float(def.get("slow_time", 1.8)), accent)
	game.on_tower_fire(self)
