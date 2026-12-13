extends Node3D

# Slash arc + magic ring, each with a Blender GLB mesh and a procedural mesh.
# Timelines are deterministic so screenshots/video can seek by waiting frames.

const SLASH_DURATION := 0.55
const RING_DURATION := 2.2

var source_mode := 0
var slash_count := 0
var ring_count := 0
var slash_active := false
var ring_active := false

var arc_pivot: Node3D
var arc_spin: Node3D
var arc_blender: Node3D
var arc_proc: MeshInstance3D
var ring_pivot: Node3D
var ring_spin: Node3D
var ring_blender: Node3D
var ring_proc: MeshInstance3D

var _arc_mats: Array[ShaderMaterial] = []
var _ring_mats: Array[ShaderMaterial] = []
var _arc_age := 0.0
var _ring_age := 0.0
var _base := {
	"tint": Color(1, 1, 1),
	"brightness": 1.0,
	"uv": 1.0,
	"opacity": 0.95,
	"dissolve": 0.0,
}
var _sparks: CPUParticles3D
var _motes: CPUParticles3D
var _glow_tex: Texture2D


func _ready() -> void:
	_glow_tex = FxProcMeshes.make_soft_texture(64, Color(1, 1, 1, 1))
	_build_arc()
	_build_ring()
	_build_particles()
	_apply_source()
	_apply_params()


func _process(delta: float) -> void:
	if slash_active:
		_arc_age += delta
		if _arc_age >= SLASH_DURATION:
			slash_active = false
			arc_spin.visible = false
		else:
			var u := _arc_age / SLASH_DURATION
			var ease_u := smoothstep(0.0, 1.0, u)
			arc_spin.scale = Vector3.ONE * (0.78 + 0.42 * ease_u)
			arc_spin.rotation.z = lerpf(-0.62, 0.46, ease_u)
			var alpha := smoothstep(0.0, 0.10, _arc_age) \
				* (1.0 - smoothstep(0.32, SLASH_DURATION, _arc_age))
			_set_active_opacity(_arc_mats, alpha)
	if ring_active:
		_ring_age += delta
		if _ring_age >= RING_DURATION:
			ring_active = false
			ring_spin.visible = false
		else:
			ring_spin.rotation.y += delta * 0.55
			var u := _ring_age / RING_DURATION
			var grow := smoothstep(0.0, 0.28, _ring_age)
			ring_spin.scale = Vector3.ONE * (0.35 + 0.72 * grow)
			var alpha := smoothstep(0.0, 0.18, _ring_age) \
				* (1.0 - smoothstep(1.45, RING_DURATION, _ring_age))
			_set_active_opacity(_ring_mats, alpha)


func _build_arc() -> void:
	arc_pivot = Node3D.new()
	arc_pivot.name = "SlashArcPivot"
	add_child(arc_pivot)
	arc_spin = Node3D.new()
	arc_spin.name = "SlashArcSpin"
	arc_spin.visible = false
	arc_pivot.add_child(arc_spin)

	var packed := load("res://assets/fx/slash_arc.glb") as PackedScene
	if packed != null:
		arc_blender = packed.instantiate() as Node3D
		arc_spin.add_child(arc_blender)
		var mat := _make_mat("res://shaders/slash_arc.gdshader")
		_arc_mats.append(mat)
		for m in arc_blender.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).material_override = mat
	else:
		push_error("missing slash_arc GLB")

	arc_proc = MeshInstance3D.new()
	arc_proc.name = "ProcSlashArc"
	arc_proc.mesh = FxProcMeshes.make_slash_arc()
	var pmat := _make_mat("res://shaders/slash_arc.gdshader")
	_arc_mats.append(pmat)
	arc_proc.material_override = pmat
	arc_spin.add_child(arc_proc)


func _build_ring() -> void:
	ring_pivot = Node3D.new()
	ring_pivot.name = "MagicRingPivot"
	ring_pivot.position = Vector3(0, 0.375, 0)
	add_child(ring_pivot)
	ring_spin = Node3D.new()
	ring_spin.name = "MagicRingSpin"
	ring_spin.visible = false
	ring_pivot.add_child(ring_spin)

	var packed := load("res://assets/fx/magic_ring.glb") as PackedScene
	if packed != null:
		ring_blender = packed.instantiate() as Node3D
		ring_spin.add_child(ring_blender)
		var mat := _make_mat("res://shaders/magic_ring.gdshader")
		_ring_mats.append(mat)
		for m in ring_blender.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).material_override = mat
	else:
		push_error("missing magic_ring GLB")

	ring_proc = MeshInstance3D.new()
	ring_proc.name = "ProcMagicRing"
	ring_proc.mesh = FxProcMeshes.make_magic_ring()
	var pmat := _make_mat("res://shaders/magic_ring.gdshader")
	_ring_mats.append(pmat)
	ring_proc.material_override = pmat
	ring_spin.add_child(ring_proc)


func _make_mat(path: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(path)
	mat.render_priority = 4
	return mat


func _build_particles() -> void:
	_sparks = CPUParticles3D.new()
	_sparks.name = "SlashSparks"
	_sparks.amount = 28
	_sparks.lifetime = 0.65
	_sparks.one_shot = true
	_sparks.explosiveness = 1.0
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_sparks.emission_sphere_radius = 0.75
	_sparks.direction = Vector3(0, 0.3, 1)
	_sparks.spread = 180.0
	_sparks.initial_velocity_min = 1.0
	_sparks.initial_velocity_max = 3.0
	_sparks.gravity = Vector3(0, -2.4, 0)
	_sparks.scale_amount_min = 0.25
	_sparks.scale_amount_max = 0.65
	_sparks.color = Color(0.75, 0.95, 1.0, 0.9)
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.14)
	_sparks.mesh = q
	_sparks.material_override = _particle_mat(true)
	_sparks.emitting = false
	add_child(_sparks)

	_motes = CPUParticles3D.new()
	_motes.name = "RingMotes"
	_motes.amount = 48
	_motes.lifetime = 1.8
	_motes.one_shot = true
	_motes.explosiveness = 0.92
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_motes.emission_ring_radius = 1.45
	_motes.emission_ring_inner_radius = 1.15
	_motes.emission_ring_height = 0.05
	_motes.emission_ring_axis = Vector3(0, 1, 0)
	_motes.direction = Vector3(0, 1, 0)
	_motes.spread = 12.0
	_motes.initial_velocity_min = 0.3
	_motes.initial_velocity_max = 1.0
	_motes.gravity = Vector3(0, 0.25, 0)
	_motes.scale_amount_min = 0.25
	_motes.scale_amount_max = 0.7
	_motes.color = Color(1.0, 0.82, 0.45, 0.9)
	var q2 := QuadMesh.new()
	q2.size = Vector2(0.12, 0.12)
	_motes.mesh = q2
	_motes.material_override = _particle_mat(true)
	_motes.emitting = false
	_motes.position = Vector3(0, 0.40, 0)
	add_child(_motes)


func _particle_mat(additive: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.albedo_texture = _glow_tex
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.no_depth_test = true
	return m


func trigger_slash(camera: Camera3D, hero_pos: Vector3) -> void:
	slash_count += 1
	slash_active = true
	_arc_age = 0.0
	var pos := hero_pos + Vector3(0, 0.98, 0)
	if camera != null:
		var to_cam := (camera.global_position - pos)
		to_cam.y = 0.0
		to_cam = to_cam.normalized()
		pos += to_cam * 0.38
		arc_pivot.global_position = pos
		arc_pivot.look_at(camera.global_position, Vector3.UP)
	arc_spin.scale = Vector3.ONE * 0.72
	arc_spin.rotation = Vector3.ZERO
	arc_spin.visible = true
	_apply_source()
	_apply_params()
	_set_active_opacity(_arc_mats, 0.0)
	if _sparks != null:
		_sparks.global_position = pos
		_sparks.restart()
		_sparks.emitting = true


func trigger_ring(hero_pos: Vector3) -> void:
	ring_count += 1
	ring_active = true
	_ring_age = 0.0
	ring_pivot.global_position = Vector3(hero_pos.x, 0.375, hero_pos.z)
	ring_spin.scale = Vector3.ONE * 0.35
	ring_spin.rotation = Vector3.ZERO
	ring_spin.visible = true
	_apply_source()
	_apply_params()
	_set_active_opacity(_ring_mats, 0.0)
	if _motes != null:
		_motes.global_position = Vector3(hero_pos.x, 0.40, hero_pos.z)
		_motes.restart()
		_motes.emitting = true


func set_source(mode: int) -> void:
	source_mode = mode
	_apply_source()


func _apply_source() -> void:
	if arc_blender != null:
		arc_blender.visible = source_mode == 0
	if arc_proc != null:
		arc_proc.visible = source_mode == 1
	if ring_blender != null:
		ring_blender.visible = source_mode == 0
	if ring_proc != null:
		ring_proc.visible = source_mode == 1


func set_tint(color: Color) -> void:
	_base["tint"] = color
	_apply_params()


func set_float_params(params: Dictionary) -> void:
	for key in params:
		_base[key] = params[key]
	_apply_params()


func _apply_params() -> void:
	for mat in _arc_mats + _ring_mats:
		mat.set_shader_parameter("u_tint", Color(
			lerpf(1.0, _base["tint"].r, 0.45),
			lerpf(1.0, _base["tint"].g, 0.45),
			lerpf(1.0, _base["tint"].b, 0.45), 1.0))
		mat.set_shader_parameter("u_brightness", float(_base["brightness"]))
		mat.set_shader_parameter("u_uv_speed", float(_base["uv"]))
		mat.set_shader_parameter("u_dissolve", float(_base["dissolve"]))
		mat.set_shader_parameter("u_opacity", float(_base["opacity"]))


func _set_active_opacity(mats: Array[ShaderMaterial], alpha: float) -> void:
	for mat in mats:
		mat.set_shader_parameter("u_opacity", clampf(float(_base["opacity"]) * alpha, 0.0, 1.0))


func get_status() -> Dictionary:
	return {
		"source": source_mode,
		"slash_count": slash_count,
		"ring_count": ring_count,
		"slash_active": slash_active,
		"ring_active": ring_active,
		"arc_meshes": [_arc_mats.size(), arc_blender != null, arc_proc != null],
		"ring_meshes": [_ring_mats.size(), ring_blender != null, ring_proc != null],
	}
