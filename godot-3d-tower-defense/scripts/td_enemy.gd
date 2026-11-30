class_name TDEnemy
extends Node3D

# 路径敌人：只沿弧长前进；护甲/魔抗/减速抗性/召唤/暴怒等差异由数据驱动。
# 渲染为 1 个合并 Mesh + 1 个接触影 + 可选光晕；血条由 UI 统一绘制（不增加 3D 节点）。

const D := preload("res://scripts/td_data.gd")
const Art := preload("res://scripts/td_art.gd")

var game: Node
var world: Node3D
var kind := "walker"
var def: Dictionary = {}
var max_hp := 60.0
var hp := 60.0
var speed := 3.1
var base_speed := 3.1
var armor := 0.0
var magic_resist := 0.0
var slow_resist := 0.0
var bounty := 6
var leak := 1
var radius := 0.5
var height := 1.6
var is_boss := false
var dist := 0.0
var alive := true
var slow_timer := 0.0
var slow_factor := 0.0
var flash := 0.0
var enraged := false
var wave_hp_scale := 1.0
var wave_speed_scale := 1.0
var _body: MeshInstance3D
var _mat: StandardMaterial3D
var _shadow: MeshInstance3D
var _glow: MeshInstance3D
var _phase := 0.0
var _summon_timer := 0.0
var _summons := 0
var _hit_scale := 0.0
var _base_glow := 1.0
var _body_scale := 1.28


func setup(game_ref: Node, world_ref: Node3D, kind_id: String, start_dist: float, hp_scale: float, speed_scale: float) -> void:
	game = game_ref
	world = world_ref
	kind = kind_id
	def = D.enemy_def(kind_id)
	is_boss = bool(def.get("boss", false))
	max_hp = float(def["hp"]) if is_boss else float(def["hp"]) * hp_scale
	hp = max_hp
	base_speed = float(def["speed"]) * speed_scale
	speed = base_speed
	armor = float(def["armor"])
	magic_resist = float(def["magic_resist"])
	slow_resist = float(def.get("slow_resist", 0.0))
	bounty = int(def["bounty"])
	leak = int(def["leak"])
	radius = float(def["radius"])
	height = float(def["height"])
	wave_hp_scale = hp_scale
	wave_speed_scale = speed_scale
	dist = maxf(0.0, start_dist)
	_phase = randf() * TAU
	_body_scale = 1.18 if is_boss else 1.28
	_summon_timer = float(def.get("summon_interval", 4.5))
	_build_visual()
	_place()


func _build_visual() -> void:
	_body = MeshInstance3D.new()
	_body.mesh = Art.build_enemy_mesh(kind)
	_mat = Art.body_material().duplicate() as StandardMaterial3D
	_mat.vertex_color_use_as_albedo = true
	_body.material_override = _mat
	_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_body)
	_shadow = Art.make_shadow(radius * 2.55)
	_shadow.position = Vector3(0, 0.022, 0)
	add_child(_shadow)
	if is_boss:
		_glow = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		_glow.mesh = q
		var gc: Color = def["accent"]
		_glow.material_override = Art.glow_material(Color(gc.r, gc.g, gc.b, 0.42 if is_boss else 0.22))
		_base_glow = 4.2 if is_boss else 1.0
		_glow.scale = Vector3.ONE * _base_glow
		_glow.position = Vector3(0, height * (1.55 if is_boss else 0.82), 0)
		_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_glow)


func _place() -> void:
	if world == null:
		return
	var p: Vector3 = world.pos_at(dist)
	position = Vector3(p.x, D.PATH_Y + 0.015, p.z)
	var dir: Vector3 = world.dir_at(dist + 0.2)
	if dir.length_squared() > 0.001:
		var want := atan2(-dir.x, -dir.z)
		rotation.y = want


func tick(dt: float) -> void:
	if not alive:
		return
	if slow_timer > 0.0:
		slow_timer = maxf(0.0, slow_timer - dt)
		if slow_timer <= 0.0:
			slow_factor = 0.0
	var eff := speed * (1.0 - slow_factor)
	dist += eff * dt
	_place()
	_phase += dt * (7.0 if kind == "runner" else (2.4 if is_boss else 4.2))
	var bob_amp := 0.055 if kind != "runner" else 0.03
	_body.position.y = absf(sin(_phase)) * bob_amp
	_body.rotation.z = sin(_phase * 1.1) * 0.035
	if is_boss:
		_body.rotation.z = sin(_phase * 0.6) * 0.018
	var mul: float = _body_scale
	if _hit_scale > 0.0:
		_hit_scale = maxf(0.0, _hit_scale - dt)
		mul *= 1.0 + 0.07 * (_hit_scale / 0.12)
	_body.scale = Vector3.ONE * mul
	if flash > 0.0:
		flash = maxf(0.0, flash - dt)
	var tint := Color(1.42, 1.42, 1.3)
	if is_boss:
		tint = Color(1.45, 1.28, 1.12)
	if flash > 0.0:
		tint = Color(1.9, 1.7, 1.35)
	elif slow_timer > 0.0:
		tint = Color(0.85, 1.05, 1.15)
	if _mat != null:
		_mat.albedo_color = tint
	if kind == "summoner" and alive:
		_summon_timer -= dt
		if _summon_timer <= 0.0 and _summons < int(def.get("summon_max", 3)):
			_summon_timer = float(def.get("summon_interval", 4.5))
			_summon_timer += randf_range(-0.3, 0.5)
			_summons += 1
			game.spawn_enemy_at(str(def.get("summon_kind", "spawnling")), dist - 1.5, wave_hp_scale, wave_speed_scale)
	if _glow != null:
		var pulse := 1.0 + 0.08 * sin(_phase * 1.7)
		_glow.scale = Vector3.ONE * _base_glow * pulse
	if is_boss and not enraged and hp < max_hp * 0.3:
		enraged = true
		speed = base_speed * 1.3
		if _glow != null:
			_glow.scale = Vector3.ONE * _base_glow * 1.5
		game.on_boss_enrage(self)
	if dist >= world.path_total - 0.05:
		alive = false
		game.on_enemy_leaked(self)


func take_damage(amount: float, magic: bool = false, source = null) -> float:
	if not alive:
		return 0.0
	var dealt := amount
	if magic:
		dealt = amount * (1.0 - magic_resist)
	else:
		dealt = maxf(1.0, amount - armor)
	hp -= dealt
	flash = 0.12
	_hit_scale = 0.12
	if game != null:
		game.on_enemy_hit(self, dealt, magic, source)
	if hp <= 0.0:
		alive = false
		if game != null:
			game.on_enemy_killed(self, source)
		queue_free()
	return dealt


func apply_slow(factor: float, duration: float) -> void:
	if not alive or slow_resist >= 1.0:
		return
	var eff := factor * (1.0 - slow_resist)
	if eff > slow_factor:
		slow_factor = eff
	slow_timer = maxf(slow_timer, duration)


func is_alive() -> bool:
	return alive


func hp_ratio() -> float:
	return clampf(hp / maxf(0.001, max_hp), 0.0, 1.0)
