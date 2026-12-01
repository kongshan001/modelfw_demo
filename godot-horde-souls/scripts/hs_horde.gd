class_name HsHorde
extends Node3D

# 潮骸群：扁平数组 + 4 个 MultiMesh（本体 / 软影 / 起手警告环）的轻量群体模拟。
# 参考 GT-G01 的“逻辑与渲染分离、节点数不随单位数增长”；但本作需要近战读招，
# 因此保留逐单位 FSM（spawn/chase/windup/recover/stagger/dying），上限 192 个。
# 分离力使用固定网格空间哈希：峰值 72 时不再做 O(n²) 成对比较。

signal mob_killed(pos: Vector3)

const MAX_MOBS := 192
const MOB_HP := 26.0
const MOB_DAMAGE := 2.0
const MOB_SPEED_MIN := 2.1
const MOB_SPEED_MAX := 2.7
const MOB_RADIUS := 0.42
const ATTACK_RANGE := 1.95
const ATTACK_HIT_RANGE := 2.35
const WINDUP_TIME := 0.55
const RECOVER_TIME := 0.55
const STRIKE_TIME := 0.12
const MAX_SIMULTANEOUS_WINDUP := 2
const ARENA_LIMIT := 19.6
const GRID_CELL := 1.2
const GRID_HALF_EXTENT := 24.0
const GRID_N := 40

enum MobState { SPAWN, CHASE, WINDUP, STRIKE, RECOVER, STAGGER, DYING }

var game: HsGame
var player: HsPlayer
var combat_active := true
var kills := 0
var peak_simultaneous := 0

var count := 0
var pos := PackedVector3Array()
var vel := PackedVector3Array()
var hp := PackedFloat32Array()
var max_hp := PackedFloat32Array()
var state := PackedByteArray()
var type := PackedByteArray()
var windup_max := PackedFloat32Array()
var timer := PackedFloat32Array()
var attack_cd := PackedFloat32Array()
var yaw := PackedFloat32Array()
var phase := PackedFloat32Array()
var spawn_t := PackedFloat32Array()
var flash := PackedFloat32Array()
var speed := PackedFloat32Array()
var _push := PackedVector3Array()

var _rng := RandomNumberGenerator.new()
var _anim_time := 0.0
var _attackers: Array[int] = []
var _grid_head := PackedInt32Array()
var _grid_next := PackedInt32Array()
var _body_instance: MultiMeshInstance3D
var _crawler_instance: MultiMeshInstance3D
var _shadow_instance: MultiMeshInstance3D
var _ring_instance: MultiMeshInstance3D
var _body_mm: MultiMesh
var _crawler_mm: MultiMesh
var _shadow_mm: MultiMesh
var _ring_mm: MultiMesh
var _husk_mesh: ArrayMesh
var _crawler_mesh: ArrayMesh


func _ready() -> void:
	name = "Horde"
	_rng.seed = 90210
	_alloc_arrays()
	_build_visuals()


func _alloc_arrays() -> void:
	pos.resize(MAX_MOBS)
	vel.resize(MAX_MOBS)
	hp.resize(MAX_MOBS)
	max_hp.resize(MAX_MOBS)
	state.resize(MAX_MOBS)
	type.resize(MAX_MOBS)
	windup_max.resize(MAX_MOBS)
	timer.resize(MAX_MOBS)
	attack_cd.resize(MAX_MOBS)
	yaw.resize(MAX_MOBS)
	phase.resize(MAX_MOBS)
	spawn_t.resize(MAX_MOBS)
	flash.resize(MAX_MOBS)
	speed.resize(MAX_MOBS)
	_push.resize(MAX_MOBS)
	_grid_head.resize(GRID_N * GRID_N)
	_grid_head.fill(-1)
	_grid_next.resize(MAX_MOBS)


func _build_visuals() -> void:
	_husk_mesh = HsMeshKit.build_husk_mesh()
	_crawler_mesh = HsMeshKit.build_crawler_mesh()
	var material := HsMeshKit.vertex_color_material_double()
	material.vertex_color_use_as_albedo = true
	_body_mm = MultiMesh.new()
	_body_mm.transform_format = MultiMesh.TRANSFORM_3D
	_body_mm.use_colors = true
	_body_mm.mesh = _husk_mesh
	_body_mm.instance_count = MAX_MOBS
	_body_mm.visible_instance_count = 0
	_body_instance = MultiMeshInstance3D.new()
	_body_instance.name = "HuskBodies"
	_body_instance.multimesh = _body_mm
	_body_instance.material_override = material
	_body_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_body_instance)

	_crawler_mm = MultiMesh.new()
	_crawler_mm.transform_format = MultiMesh.TRANSFORM_3D
	_crawler_mm.use_colors = true
	_crawler_mm.mesh = _crawler_mesh
	_crawler_mm.instance_count = MAX_MOBS
	_crawler_mm.visible_instance_count = 0
	_crawler_instance = MultiMeshInstance3D.new()
	_crawler_instance.name = "CrawlerBodies"
	_crawler_instance.multimesh = _crawler_mm
	_crawler_instance.material_override = material
	_crawler_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_crawler_instance)

	_shadow_mm = MultiMesh.new()
	_shadow_mm.transform_format = MultiMesh.TRANSFORM_3D
	_shadow_mm.mesh = HsMeshKit.build_flat_quad()
	_shadow_mm.instance_count = MAX_MOBS
	_shadow_mm.visible_instance_count = 0
	_shadow_instance = MultiMeshInstance3D.new()
	_shadow_instance.name = "HuskShadows"
	_shadow_instance.multimesh = _shadow_mm
	_shadow_instance.material_override = HsMeshKit.shadow_material()
	_shadow_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow_instance)

	_ring_mm = MultiMesh.new()
	_ring_mm.transform_format = MultiMesh.TRANSFORM_3D
	_ring_mm.use_colors = true
	_ring_mm.mesh = HsMeshKit.build_ring_mesh()
	_ring_mm.instance_count = MAX_MOBS
	_ring_mm.visible_instance_count = 0
	var ring_material := HsMeshKit.additive_ring_material(Color(1.0, 0.5, 0.25, 0.8))
	ring_material.vertex_color_use_as_albedo = true
	_ring_instance = MultiMeshInstance3D.new()
	_ring_instance.name = "HuskTelegraphs"
	_ring_instance.multimesh = _ring_mm
	_ring_instance.material_override = ring_material
	_ring_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring_instance)


# ------------------------------------------------------------------ 生成 / 清理

func spawn_batch(amount: int, center: Vector3, radius_min: float, radius_max: float, wave: int) -> int:
	var spawned := 0
	var base_angle := _rng.randf() * TAU
	for k in amount:
		var angle := base_angle + TAU * float(k) / float(maxi(amount, 1)) + _rng.randf_range(-0.16, 0.16)
		var radius := _rng.randf_range(radius_min, radius_max)
		var position := center + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		position.y = 0.05
		if _spawn_one(position, wave, k):
			spawned += 1
	peak_simultaneous = maxi(peak_simultaneous, count)
	_update_visuals()
	return spawned


func spawn_cluster(center: Vector3, amount: int, wave: int, spread: float = 2.4) -> int:
	# 簇状补位：每簇 8–12 只，围绕一个视野边缘的簇心随机散开，而不是均匀撒环。
	var spawned := 0
	for k in amount:
		var angle := _rng.randf() * TAU
		var radius := sqrt(_rng.randf()) * spread
		var position := center + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		position.y = 0.05
		if _spawn_one(position, wave, k):
			spawned += 1
	peak_simultaneous = maxi(peak_simultaneous, count)
	_update_visuals()
	return spawned


func _spawn_one(position: Vector3, wave: int, batch_index: int) -> bool:
	if count >= MAX_MOBS:
		return false
	var i := count
	count += 1
	var is_crawler := batch_index % 3 == 2
	pos[i] = position
	vel[i] = Vector3.ZERO
	type[i] = 1 if is_crawler else 0
	max_hp[i] = (18.0 if is_crawler else MOB_HP) * (1.0 + 0.07 * float(wave))
	hp[i] = max_hp[i]
	state[i] = MobState.SPAWN
	timer[i] = 0.7 + _rng.randf_range(0.0, 0.35)
	attack_cd[i] = _rng.randf_range(0.5, 1.4)
	var face := player.global_position if player != null and is_instance_valid(player) else Vector3.ZERO
	yaw[i] = atan2(-(face.x - position.x), -(face.z - position.z))
	phase[i] = _rng.randf() * TAU
	spawn_t[i] = 0.0
	flash[i] = 0.0
	windup_max[i] = 0.4 if is_crawler else WINDUP_TIME
	speed[i] = _rng.randf_range(3.0, 3.5) if is_crawler else _rng.randf_range(MOB_SPEED_MIN, MOB_SPEED_MAX)
	return true


func clear() -> void:
	count = 0
	_attackers.clear()
	_body_mm.visible_instance_count = 0
	_crawler_mm.visible_instance_count = 0
	_shadow_mm.visible_instance_count = 0
	_ring_mm.visible_instance_count = 0


func alive_count() -> int:
	var alive := 0
	for i in count:
		if state[i] != MobState.DYING:
			alive += 1
	return alive


func set_combat_active(value: bool) -> void:
	combat_active = value


func calm() -> void:
	for i in count:
		if state[i] == MobState.WINDUP or state[i] == MobState.STRIKE:
			state[i] = MobState.CHASE
			timer[i] = 0.0
		vel[i] = Vector3.ZERO


# ------------------------------------------------------------------ 主循环

func _physics_process(delta: float) -> void:
	_anim_time += delta
	if count == 0:
		return
	if player == null or not is_instance_valid(player):
		return
	var ppos := player.global_position
	_attackers.clear()
	for i in count:
		if state[i] == MobState.WINDUP:
			_attackers.append(i)
	for k in MAX_MOBS:
		_push[k] = Vector3.ZERO
	_build_grid()
	for i in count:
		flash[i] = maxf(0.0, flash[i] - delta)
		attack_cd[i] = maxf(0.0, attack_cd[i] - delta)
		match state[i]:
			MobState.SPAWN:
				spawn_t[i] += delta
				timer[i] -= delta
				if timer[i] <= 0.0:
					state[i] = MobState.CHASE
			MobState.CHASE:
				_chase(i, ppos, delta)
			MobState.WINDUP:
				timer[i] -= delta
				_face_player(i, ppos, delta, 3.2)
				if timer[i] <= 0.0:
					state[i] = MobState.STRIKE
					timer[i] = STRIKE_TIME
					_strike(i, ppos)
			MobState.STRIKE:
				timer[i] -= delta
				if timer[i] <= 0.0:
					state[i] = MobState.RECOVER
					timer[i] = RECOVER_TIME
			MobState.RECOVER:
				timer[i] -= delta
				if timer[i] <= 0.0:
					state[i] = MobState.CHASE
			MobState.STAGGER:
				timer[i] -= delta
				if timer[i] <= 0.0:
					state[i] = MobState.CHASE
			MobState.DYING:
				timer[i] -= delta
		# 分离力：固定网格空间哈希，只比较 3×3 邻格；峰值 192 也是 O(n·邻域)。
		_separation_push(i)
		if state[i] != MobState.DYING:
			var to_player := ppos - pos[i]
			to_player.y = 0.0
			var pd := to_player.length()
			if pd > 0.01 and pd < 1.05:
				_push[i] -= to_player / pd * (1.05 - pd) * 10.0
			pos[i] += _push[i] * delta
			vel[i] = vel[i].lerp(Vector3.ZERO, clampf(delta * 4.0, 0.0, 1.0))
			pos[i] += vel[i] * delta
			_clamp_arena(i)
			if state[i] == MobState.SPAWN:
				pos[i].y = 0.05
	# 移除消散完毕的个体（与末尾交换，保持数组紧凑）
	var i := count - 1
	while i >= 0:
		if state[i] == MobState.DYING and timer[i] <= 0.0:
			_remove(i)
		i -= 1
	_update_visuals()


func _chase(i: int, ppos: Vector3, delta: float) -> void:
	var to_player := ppos - pos[i]
	to_player.y = 0.0
	var dist := to_player.length()
	if dist > 0.01:
		_face_player(i, ppos, delta, 6.5)
	if not combat_active:
		vel[i] = Vector3.ZERO
		return
	if dist <= ATTACK_RANGE:
		vel[i] = Vector3.ZERO
		if attack_cd[i] <= 0.0 and _attackers.size() < MAX_SIMULTANEOUS_WINDUP:
			state[i] = MobState.WINDUP
			timer[i] = WINDUP_TIME
			attack_cd[i] = _rng.randf_range(1.8, 2.8)
			_attackers.append(i)
	else:
		var dir := to_player / dist
		vel[i] = dir * speed[i]


func _face_player(i: int, ppos: Vector3, delta: float, turn_speed: float) -> void:
	var dx := ppos.x - pos[i].x
	var dz := ppos.z - pos[i].z
	var target_yaw := atan2(-dx, -dz)
	yaw[i] = lerp_angle(yaw[i], target_yaw, clampf(delta * turn_speed, 0.0, 1.0))


func _strike(i: int, ppos: Vector3) -> void:
	if not combat_active:
		return
	var diff := ppos - pos[i]
	diff.y = 0.0
	var crawler := type[i] == 1
	if crawler and diff.length() > 0.2:
		# 裂齿在扑击帧前跃近一小步
		var lunge := diff.normalized() * minf(0.75, diff.length())
		pos[i] += lunge
	var hit_range := 2.15 if crawler else ATTACK_HIT_RANGE
	var damage := 1.5 if crawler else MOB_DAMAGE
	if diff.length() <= hit_range:
		var result: String = game.player_receive_attack(damage, pos[i], true, "mob")
		if result == "parried":
			stagger(i, 1.45)


func _build_grid() -> void:
	_grid_head.fill(-1)
	for i in count:
		if state[i] == MobState.DYING:
			continue
		var idx := _grid_index(pos[i])
		_grid_next[i] = _grid_head[idx]
		_grid_head[idx] = i


func _grid_index(point: Vector3) -> int:
	var gx := clampi(int((point.x + GRID_HALF_EXTENT) / GRID_CELL), 0, GRID_N - 1)
	var gz := clampi(int((point.z + GRID_HALF_EXTENT) / GRID_CELL), 0, GRID_N - 1)
	return gz * GRID_N + gx


func _separation_push(i: int) -> void:
	if state[i] == MobState.DYING:
		return
	var gx := clampi(int((pos[i].x + GRID_HALF_EXTENT) / GRID_CELL), 0, GRID_N - 1)
	var gz := clampi(int((pos[i].z + GRID_HALF_EXTENT) / GRID_CELL), 0, GRID_N - 1)
	var min_dist := MOB_RADIUS * 2.0
	for dz in [-1, 0, 1]:
		var nz: int = gz + int(dz)
		if nz < 0 or nz >= GRID_N:
			continue
		for dx in [-1, 0, 1]:
			var nx: int = gx + int(dx)
			if nx < 0 or nx >= GRID_N:
				continue
			var j := _grid_head[nz * GRID_N + nx]
			while j != -1:
				if j > i and state[j] != MobState.DYING:
					var diff := pos[j] - pos[i]
					diff.y = 0.0
					var dist := diff.length()
					if dist > 0.001 and dist < min_dist:
						var push := diff / dist * (min_dist - dist) * 6.5
						_push[i] -= push
						_push[j] += push
				j = _grid_next[j]


func _clamp_arena(i: int) -> void:
	var flat := Vector2(pos[i].x, pos[i].z)
	if flat.length() > ARENA_LIMIT:
		flat = flat.normalized() * ARENA_LIMIT
		pos[i].x = flat.x
		pos[i].z = flat.y


func _remove(i: int) -> void:
	var last := count - 1
	if i != last:
		pos[i] = pos[last]
		vel[i] = vel[last]
		hp[i] = hp[last]
		max_hp[i] = max_hp[last]
		state[i] = state[last]
		type[i] = type[last]
		windup_max[i] = windup_max[last]
		timer[i] = timer[last]
		attack_cd[i] = attack_cd[last]
		yaw[i] = yaw[last]
		phase[i] = phase[last]
		spawn_t[i] = spawn_t[last]
		flash[i] = flash[last]
		speed[i] = speed[last]
	count -= 1


# ------------------------------------------------------------------ 受击 / 控制

func damage_sector(origin: Vector3, forward: Vector3, reach: float, half_angle: float, damage: float) -> Dictionary:
	var hits := 0
	var killed := 0
	var hit_positions: Array[Vector3] = []
	var kill_positions: Array[Vector3] = []
	var cos_limit := cos(half_angle)
	for i in count:
		if state[i] == MobState.DYING:
			continue
		if state[i] == MobState.SPAWN and spawn_t[i] < 0.35:
			continue
		var diff := pos[i] - origin
		diff.y = 0.0
		var dist := diff.length()
		if dist > reach + 0.4:
			continue
		if dist > 0.05 and forward.dot(diff / dist) < cos_limit:
			continue
		hits += 1
		hit_positions.append(pos[i] + Vector3.UP * 0.9)
		hp[i] -= damage
		flash[i] = 0.14
		var knock := 1.0 if damage < 25.0 else 2.0
		vel[i] += diff.normalized() * knock if dist > 0.05 else forward * knock
		if hp[i] <= 0.0:
			state[i] = MobState.DYING
			timer[i] = 0.4
			killed += 1
			kill_positions.append(pos[i])
			kills += 1
			mob_killed.emit(pos[i])
		else:
			state[i] = MobState.STAGGER
			timer[i] = 0.34
	return {"hits": hits, "kills": killed, "hit_positions": hit_positions, "kill_positions": kill_positions}


func stagger(i: int, duration: float) -> void:
	if i < 0 or i >= count:
		return
	if state[i] == MobState.DYING:
		return
	state[i] = MobState.STAGGER
	timer[i] = duration


func windup_near(from: Vector3, max_dist: float) -> bool:
	for i in count:
		if state[i] == MobState.WINDUP and pos[i].distance_to(from) <= max_dist:
			return true
	return false


func windup_min(from: Vector3, max_dist: float) -> float:
	var best := 99.0
	for i in count:
		if state[i] == MobState.WINDUP and pos[i].distance_to(from) <= max_dist:
			best = minf(best, timer[i])
	return best


func count_near(from: Vector3, max_dist: float) -> int:
	var total := 0
	for i in count:
		if state[i] != MobState.DYING and pos[i].distance_to(from) <= max_dist:
			total += 1
	return total


func nearest_position(from: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var best_dist := 1e9
	for i in count:
		if state[i] == MobState.DYING:
			continue
		var d := pos[i].distance_squared_to(from)
		if d < best_dist:
			best_dist = d
			best = pos[i]
	return best


# ------------------------------------------------------------------ 渲染

func _update_visuals() -> void:
	_body_mm.visible_instance_count = count
	_crawler_mm.visible_instance_count = count
	_shadow_mm.visible_instance_count = count
	_ring_mm.visible_instance_count = count
	for i in count:
		var s := 1.0
		if state[i] == MobState.SPAWN:
			s = clampf(spawn_t[i] / 0.55, 0.12, 1.0)
			s = s * s * (3.0 - 2.0 * s)
		elif state[i] == MobState.DYING:
			s = clampf(timer[i] / 0.4, 0.0, 1.0) * 0.9
		var crawler := type[i] == 1
		var bob := sin(_anim_time * (8.5 if crawler else 6.5) + phase[i]) * (0.05 if crawler else 0.035)
		var basis := Basis(Vector3.UP, yaw[i])
		if state[i] == MobState.WINDUP:
			var t := 1.0 - clampf(timer[i] / maxf(windup_max[i], 0.01), 0.0, 1.0)
			basis = basis * Basis(Vector3.RIGHT, -0.18 - 0.12 * t)
		elif state[i] == MobState.STRIKE:
			basis = basis * Basis(Vector3.RIGHT, 0.26)
		elif state[i] == MobState.STAGGER:
			basis = basis * Basis(Vector3.RIGHT, 0.32) * Basis(Vector3.FORWARD, 0.16)
		basis = basis.scaled(Vector3.ONE * s)
		var origin := pos[i] + Vector3.UP * bob
		var hidden_basis := Basis.from_scale(Vector3(0.001, 0.001, 0.001))
		if crawler:
			_crawler_mm.set_instance_transform(i, Transform3D(basis, origin))
			_body_mm.set_instance_transform(i, Transform3D(hidden_basis, Vector3(0.0, -50.0, 0.0)))
		else:
			_body_mm.set_instance_transform(i, Transform3D(basis, origin))
			_crawler_mm.set_instance_transform(i, Transform3D(hidden_basis, Vector3(0.0, -50.0, 0.0)))
		var varia := 0.88 + 0.12 * sin(phase[i] * 2.3)
		var tint := Color(varia, 1.0, 0.92 + 0.08 * cos(phase[i] * 1.7), 1.0)
		if crawler:
			tint = Color(1.05, 0.78, 0.65, 1.0) * Color(varia, 1.0, 1.0, 1.0)
		if state[i] == MobState.WINDUP:
			var t2 := 1.0 - clampf(timer[i] / maxf(windup_max[i], 0.01), 0.0, 1.0)
			tint = tint.lerp(Color(1.55, 0.62, 0.34, 1.0), 0.4 + 0.6 * t2)
		elif state[i] == MobState.STAGGER:
			tint = Color(0.65, 0.95, 1.25, 1.0)
		elif state[i] == MobState.SPAWN:
			tint = Color(0.55, 0.9, 0.85, 1.0)
		if flash[i] > 0.0:
			tint = Color(1.8, 1.8, 1.8, 1.0)
		_body_mm.set_instance_color(i, tint)
		_crawler_mm.set_instance_color(i, tint)

		var shadow_size := 1.05 if crawler else 1.3
		var shadow_basis := Basis(Vector3.UP, yaw[i]) * Basis(Vector3.RIGHT, -PI * 0.5)
		shadow_basis = shadow_basis.scaled(Vector3(shadow_size * s, 1.0, shadow_size * s))
		_shadow_mm.set_instance_transform(i, Transform3D(shadow_basis, pos[i] + Vector3.UP * 0.025))

		var ring_scale := 0.0
		var ring_color := Color(1.0, 0.5, 0.25, 0.0)
		if state[i] == MobState.WINDUP:
			var t3 := 1.0 - clampf(timer[i] / maxf(windup_max[i], 0.01), 0.0, 1.0)
			ring_scale = (1.45 + 0.85 * t3) * 2.0
			ring_color = Color(1.6, 0.52, 0.22, 0.32 + 0.42 * t3)
		var ring_basis := Basis.from_scale(Vector3(ring_scale, 1.0, ring_scale))
		_ring_mm.set_instance_transform(i, Transform3D(ring_basis, pos[i] + Vector3.UP * 0.03))
		_ring_mm.set_instance_color(i, ring_color)
