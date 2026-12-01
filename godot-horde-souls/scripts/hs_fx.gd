class_name HsFx
extends Node3D

# 轻量战斗特效：斩击弧、火花、地面环、残影、伤害数字、击杀爆散。
# 伤害数字走固定 24 槽数据池，由 HUD 统一投影绘制（0 额外 Label3D draw call）；
# 击杀爆散走单个 MultiMesh（192 片 / 1 draw call），避免每杀生成 CPUParticles。
# 其余瞬时特效仍为 1–2 个节点、0.2–0.6s 自动释放。

const DAMAGE_POOL := 24
const DAMAGE_LIFE := 0.75
const BURST_POOL := 192
const BURST_MIN := 6
const BURST_MAX := 10

var dn_pos := PackedVector3Array()
var dn_value := PackedInt32Array()
var dn_color := PackedColorArray()
var dn_crit := PackedByteArray()
var dn_life := PackedFloat32Array()
var dn_max_life := PackedFloat32Array()
var damage_numbers_peak := 0
var damage_numbers_visible_peak := 0
var damage_numbers_spawned := 0

var _dn_cursor := 0
var _burst_pos := PackedVector3Array()
var _burst_vel := PackedVector3Array()
var _burst_life := PackedFloat32Array()
var _burst_max_life := PackedFloat32Array()
var _burst_color := PackedColorArray()
var _burst_cursor := 0
var _burst_instance: MultiMeshInstance3D
var _burst_mm: MultiMesh
var _spark_mesh: QuadMesh
var _spark_material: StandardMaterial3D
var _slash_mesh: ArrayMesh
var _spin_mesh: ArrayMesh
var _ring_mesh: TorusMesh
var _afterimage_texture: ImageTexture
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 4417
	_spark_mesh = QuadMesh.new()
	_spark_mesh.size = Vector2(0.08, 0.08)
	_spark_material = StandardMaterial3D.new()
	_spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_spark_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_spark_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_spark_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_spark_material.albedo_color = Color(1.0, 0.85, 0.45, 1.0)
	_spark_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	# P0-3 刀光用“细月牙带”而非实心扇面：内半径 0.80，避免俯视时糊满屏幕。
	_slash_mesh = _build_slash_mesh(0.80, 1.55)
	_spin_mesh = _build_slash_mesh(0.76, PI)
	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.94
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.rings = 24
	_ring_mesh.ring_segments = 48
	_afterimage_texture = HsMeshKit.radial_texture(64, 1.5)
	_alloc_damage_pool()
	_build_burst_pool()


func _alloc_damage_pool() -> void:
	dn_pos.resize(DAMAGE_POOL)
	dn_value.resize(DAMAGE_POOL)
	dn_color.resize(DAMAGE_POOL)
	dn_crit.resize(DAMAGE_POOL)
	dn_life.resize(DAMAGE_POOL)
	dn_max_life.resize(DAMAGE_POOL)
	dn_life.fill(0.0)
	dn_max_life.fill(DAMAGE_LIFE)


func _build_burst_pool() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.16)
	_burst_mm = MultiMesh.new()
	_burst_mm.transform_format = MultiMesh.TRANSFORM_3D
	_burst_mm.use_colors = true
	_burst_mm.mesh = quad
	_burst_mm.instance_count = BURST_POOL
	_burst_mm.visible_instance_count = BURST_POOL
	var mat := HsMeshKit.unshaded(Color(1.0, 1.0, 1.0, 1.0))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_burst_instance = MultiMeshInstance3D.new()
	_burst_instance.name = "KillBursts"
	_burst_instance.multimesh = _burst_mm
	_burst_instance.material_override = mat
	_burst_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_burst_instance)
	_burst_pos.resize(BURST_POOL)
	_burst_vel.resize(BURST_POOL)
	_burst_life.resize(BURST_POOL)
	_burst_max_life.resize(BURST_POOL)
	_burst_color.resize(BURST_POOL)
	_burst_life.fill(0.0)
	var hidden := Basis.from_scale(Vector3(0.001, 0.001, 0.001))
	for i in BURST_POOL:
		_burst_mm.set_instance_transform(i, Transform3D(hidden, Vector3(0.0, -100.0, 0.0)))
		_burst_mm.set_instance_color(i, Color(0.0, 0.0, 0.0, 0.0))


func _process(delta: float) -> void:
	_age_damage_numbers(delta)
	_age_bursts(delta)


func _age_damage_numbers(delta: float) -> void:
	var active := 0
	for i in DAMAGE_POOL:
		if dn_life[i] <= 0.0:
			continue
		dn_life[i] = maxf(0.0, dn_life[i] - delta)
		if dn_life[i] > 0.0:
			active += 1
	damage_numbers_peak = maxi(damage_numbers_peak, active)


func _age_bursts(delta: float) -> void:
	for i in BURST_POOL:
		if _burst_life[i] <= 0.0:
			continue
		_burst_life[i] = maxf(0.0, _burst_life[i] - delta)
		_burst_vel[i].y -= 9.0 * delta
		_burst_pos[i] += _burst_vel[i] * delta
		var t := _burst_life[i] / maxf(_burst_max_life[i], 0.001)
		var scale := 0.05 + 0.22 * t
		var basis := Basis(Vector3.RIGHT, -PI * 0.5).scaled(Vector3.ONE * scale)
		_burst_mm.set_instance_transform(i, Transform3D(basis, _burst_pos[i]))
		var color := _burst_color[i]
		_burst_mm.set_instance_color(i, Color(color.r, color.g, color.b, t))
		if _burst_life[i] <= 0.0:
			_burst_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(0.001, 0.001, 0.001)), Vector3(0.0, -100.0, 0.0)))


func _build_slash_mesh(inner: float, half_angle: float) -> ArrayMesh:
	# 水平弧形刀光：细月牙带（内半径 0.80/0.76）+ 均匀顶点色。
	# 亮度/透明度全部交给 material albedo alpha tween，避免逐三角形色差产生“涡轮条纹”。
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 48
	var angle_start := -half_angle
	var angle_end := half_angle
	var outer := 1.0
	var solid := Color(1.0, 1.0, 1.0, 1.0)
	for i in segments:
		var t0 := float(i) / float(segments)
		var t1 := float(i + 1) / float(segments)
		var a0 := lerpf(angle_start, angle_end, t0)
		var a1 := lerpf(angle_start, angle_end, t1)
		var p0 := Vector3(sin(a0) * inner, 0.0, -cos(a0) * inner)
		var p1 := Vector3(sin(a1) * inner, 0.0, -cos(a1) * inner)
		var p2 := Vector3(sin(a1) * outer, 0.0, -cos(a1) * outer)
		var p3 := Vector3(sin(a0) * outer, 0.0, -cos(a0) * outer)
		_tri(st, p0, p1, p2, solid, solid, solid)
		_tri(st, p0, p2, p3, solid, solid, solid)
	return st.commit()


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var normal := Vector3.UP
	st.set_normal(normal)
	st.set_color(ca)
	st.set_uv(Vector2.ZERO)
	st.add_vertex(a)
	st.set_normal(normal)
	st.set_color(cb)
	st.set_uv(Vector2.ZERO)
	st.add_vertex(b)
	st.set_normal(normal)
	st.set_color(cc)
	st.set_uv(Vector2.ZERO)
	st.add_vertex(c)


func slash(origin: Vector3, yaw: float, color: Color, reach: float, heavy: bool = false, spin: bool = false, size_mult: float = 1.5) -> void:
	# P0-3：每击 4 层 = 核心（白青）+ 辉光（外扩 halo）+ 粒子（由 game 生成火花）
	# + 地面（0.6R 尘环）。2 张纹理以内（arc mesh + 径向渐变），新增 ≈4 dc/击。
	var visual_radius := reach * size_mult
	var core_color := color.lerp(HsMeshKit.PAL_EMBER_TEAL_HI, 0.12)
	var halo_color := color
	_spawn_arc(origin, yaw, core_color, visual_radius, 0.38 if not heavy else 0.46, 0.24, heavy, spin)
	_spawn_arc(origin, yaw, halo_color, visual_radius * 1.16, 0.16, 0.30, heavy, spin)
	if heavy:
		# 冲击波：粗外环 + 碎石灰（α 0.38，避免压过刀光）
		ring(origin + Vector3.UP * 0.06, HsMeshKit.PAL_EMBER_TEAL, visual_radius * 0.9, 0.32, 0.38)
		dust(origin, Color(0.62, 0.58, 0.50), 8)
	else:
		ring(origin + Vector3.UP * 0.05, halo_color, visual_radius * 0.58, 0.28, 0.30)
		dust(origin, Color(0.55, 0.62, 0.60), 4)


func _spawn_arc(origin: Vector3, yaw: float, color: Color, radius: float, alpha_boost: float, life: float, heavy: bool, spin: bool) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = _spin_mesh if spin else _slash_mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(color.r, color.g, color.b, alpha_boost)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	instance.material_override = mat
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = origin + Vector3(0.0, 1.0 if not heavy else 1.12, 0.0)
	instance.rotation = Vector3(-0.12, yaw, 0.0)
	instance.scale = Vector3.ONE * radius
	add_child(instance)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(instance, "scale", Vector3.ONE * radius * (1.16 if alpha_boost > 0.5 else 1.22), life)
	tween.tween_property(mat, "albedo_color", Color(color.r, color.g, color.b, 0.0), life)
	tween.chain().tween_callback(instance.queue_free)


func parry_burst(pos: Vector3) -> void:
	# 弹反：白金同心双环 + 金印 + 12 金火花（P0-3）。
	ring(pos + Vector3.UP * 0.9, Color(1.0, 0.97, 0.88), 1.0, 0.18)
	ring(pos + Vector3.UP * 0.9, HsMeshKit.PAL_GOLD, 1.3, 0.24)
	ring(pos + Vector3.UP * 0.06, HsMeshKit.PAL_GOLD, 1.45, 0.34)
	sparks(pos + Vector3.UP * 0.9, HsMeshKit.PAL_GOLD, 12, 5.6)


func break_burst(pos: Vector3, scale: float = 1.0) -> void:
	# 架势崩溃：白青双冲击波 + 30 火花（P0-3 能量层，给 03/05 证据帧提供高亮）。
	ring(pos + Vector3.UP * 0.10, HsMeshKit.PAL_EMBER_TEAL_CORE, 4.2 * scale, 0.55, 0.75)
	ring(pos + Vector3.UP * 0.06, HsMeshKit.PAL_EMBER_TEAL, 3.4 * scale, 0.65, 0.55)
	ring(pos + Vector3.UP * 1.0, HsMeshKit.PAL_EMBER_TEAL_HI, 2.2 * scale, 0.35, 0.5)
	sparks(pos + Vector3.UP * 1.2, HsMeshKit.PAL_EMBER_TEAL_HI, 36, 7.5)


func execution_burst(pos: Vector3) -> void:
	# 处决：白闪由 HUD 负责；这里是白环 + 8 余烬骨屑 + 地面灰印。
	ring(pos, Color(1.0, 0.98, 0.92), 1.9, 0.32)
	death_burst(pos, HsMeshKit.PAL_BONE, 10)
	sparks(pos + Vector3.UP * 0.8, HsMeshKit.PAL_EMBER_TEAL_HI, 10, 4.6)


func ring(pos: Vector3, color: Color, radius: float = 1.0, duration: float = 0.42, alpha: float = 0.55) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = _ring_mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	instance.material_override = mat
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = pos + Vector3(0.0, 0.06, 0.0)
	instance.scale = Vector3.ONE * radius
	add_child(instance)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(instance, "scale", Vector3.ONE * radius * 1.5, duration)
	tween.tween_property(mat, "albedo_color", Color(color.r, color.g, color.b, 0.0), duration)
	tween.chain().tween_callback(instance.queue_free)


func sparks(pos: Vector3, color: Color, amount: int = 14, spread: float = 4.2) -> void:
	var particles := CPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = 0.5
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.16
	particles.direction = Vector3.UP
	particles.spread = 180.0
	particles.initial_velocity_min = 1.2
	particles.initial_velocity_max = spread
	particles.gravity = Vector3(0.0, -7.0, 0.0)
	particles.scale_amount_min = 0.5
	particles.scale_amount_max = 1.3
	particles.mesh = _spark_mesh
	var mat := _spark_material.duplicate() as StandardMaterial3D
	mat.albedo_color = color
	particles.material_override = mat
	particles.position = pos + Vector3.UP * 0.95
	particles.emitting = true
	add_child(particles)
	get_tree().create_timer(0.9).timeout.connect(particles.queue_free)


func dust(pos: Vector3, color: Color = Color(0.62, 0.58, 0.5), amount: int = 6) -> void:
	var particles := CPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = 0.7
	particles.one_shot = true
	particles.explosiveness = 0.9
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.3
	particles.direction = Vector3.UP
	particles.spread = 80.0
	particles.initial_velocity_min = 0.5
	particles.initial_velocity_max = 1.6
	particles.gravity = Vector3(0.0, 1.1, 0.0)
	particles.scale_amount_min = 1.2
	particles.scale_amount_max = 2.6
	particles.mesh = _spark_mesh
	var mat := _spark_material.duplicate() as StandardMaterial3D
	mat.albedo_color = Color(color.r, color.g, color.b, 0.32)
	particles.material_override = mat
	particles.position = pos + Vector3.UP * 0.1
	particles.emitting = true
	add_child(particles)
	get_tree().create_timer(1.1).timeout.connect(particles.queue_free)


func death_burst(pos: Vector3, color: Color = Color(0.5, 0.85, 0.78), amount_override: int = -1) -> void:
	# 击杀溶解 6–10 片灰烬，池化在 1 个 MultiMesh 里；不新建节点（P0-3）。
	var amount := amount_override if amount_override > 0 else BURST_MIN + _rng.randi_range(0, BURST_MAX - BURST_MIN)
	for k in amount:
		var i := _burst_cursor
		_burst_cursor = (_burst_cursor + 1) % BURST_POOL
		var angle := _rng.randf() * TAU
		var speed := _rng.randf_range(1.2, 3.2)
		_burst_pos[i] = pos + Vector3(0.0, 0.5 + _rng.randf_range(0.0, 0.6), 0.0)
		_burst_vel[i] = Vector3(cos(angle) * speed, _rng.randf_range(1.6, 3.2), sin(angle) * speed)
		_burst_life[i] = _rng.randf_range(0.34, 0.52)
		_burst_max_life[i] = _burst_life[i]
		var tint := color.lerp(Color(0.85, 0.55, 0.3), _rng.randf() * 0.5)
		_burst_color[i] = tint
		var basis := Basis(Vector3.RIGHT, -PI * 0.5).scaled(Vector3.ONE * 0.2)
		_burst_mm.set_instance_transform(i, Transform3D(basis, _burst_pos[i]))
		_burst_mm.set_instance_color(i, Color(tint.r, tint.g, tint.b, 1.0))


func afterimage(pos: Vector3, yaw: float, color: Color) -> void:
	var instance := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.82, 1.55)
	instance.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = _afterimage_texture
	mat.albedo_color = Color(color.r, color.g, color.b, 0.32)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	instance.material_override = mat
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.position = pos + Vector3.UP * 0.82
	instance.rotation = Vector3(0.0, yaw, 0.0)
	add_child(instance)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(mat, "albedo_color", Color(color.r, color.g, color.b, 0.0), 0.3)
	tween.tween_property(instance, "scale", Vector3(0.72, 0.9, 0.72), 0.3)
	tween.chain().tween_callback(instance.queue_free)


func damage_number(pos: Vector3, value: int, color: Color, critical: bool = false) -> void:
	var i := _dn_cursor
	_dn_cursor = (_dn_cursor + 1) % DAMAGE_POOL
	dn_pos[i] = pos + Vector3(0.0, 1.65, 0.0)
	dn_value[i] = value
	dn_color[i] = color
	dn_crit[i] = 1 if critical else 0
	dn_life[i] = DAMAGE_LIFE
	dn_max_life[i] = DAMAGE_LIFE
	damage_numbers_spawned += 1


func note_visible_damage_numbers(count: int) -> void:
	damage_numbers_visible_peak = maxi(damage_numbers_visible_peak, count)


func active_damage_numbers() -> int:
	var active := 0
	for i in DAMAGE_POOL:
		if dn_life[i] > 0.0:
			active += 1
	return active


func burst_light(pos: Vector3, color: Color, energy: float = 2.8, light_range: float = 4.5) -> void:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.shadow_enabled = false
	light.position = pos + Vector3.UP * 1.2
	add_child(light)
	var tween := create_tween()
	tween.tween_property(light, "light_energy", 0.0, 0.35)
	tween.tween_callback(light.queue_free)


func clear_effects() -> void:
	for child in get_children():
		if child == _burst_instance:
			continue
		child.queue_free()
	for i in DAMAGE_POOL:
		dn_life[i] = 0.0
	for i in BURST_POOL:
		_burst_life[i] = 0.0
		_burst_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(0.001, 0.001, 0.001)), Vector3(0.0, -100.0, 0.0)))
	damage_numbers_peak = active_damage_numbers()
	damage_numbers_visible_peak = 0
