class_name RaceFX
extends Node3D

# 粒子层：落地尘土 / 碰撞火花 / 加速火花 / 冲线彩带 / 空中微尘。
# GL Compatibility 下使用 CPUParticles3D（无 GPU trail），材质全部 unshaded + 程序化径向纹理。

const GOLD := Color(1.0, 0.78, 0.34, 0.95)
const CORAL := Color(0.96, 0.45, 0.37, 0.95)
const TEAL := Color(0.27, 0.84, 0.75, 0.95)
const CREAM := Color(0.96, 0.90, 0.78, 0.95)
const DUST := Color(0.80, 0.66, 0.46, 0.55)

var scene: Node
var _sparks: CPUParticles3D
var _dust: CPUParticles3D
var _boost: CPUParticles3D
var _confetti: CPUParticles3D
var _motes: CPUParticles3D

func setup(scene_ref: Node) -> void:
	scene = scene_ref
	_sparks = _make_particles("Sparks", 22, 0.55, 0.26, true, Vector3(0, -12, 0), 80.0, 3.0, 8.0, Color(1, 1, 1, 1))
	_sparks.color = GOLD
	_dust = _make_particles("LandingDust", 18, 0.85, 0.55, true, Vector3(0, -0.8, 0), 85.0, 1.2, 3.4, Color(1, 1, 1, 1))
	_dust.color = DUST
	_boost = _make_particles("BoostBurst", 26, 0.6, 0.30, true, Vector3(0, -1.5, 0), 75.0, 2.5, 6.5, Color(1, 1, 1, 1))
	_boost.color = GOLD
	_confetti = _make_particles("Confetti", 76, 2.4, 0.28, true, Vector3(0, -8.5, 0), 55.0, 6.0, 13.0, Color(1, 1, 1, 1))
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.34, 0.68, 1.0])
	ramp.colors = PackedColorArray([GOLD, CORAL, TEAL, CREAM])
	_confetti.color_ramp = ramp
	_motes = _make_particles("AirMotes", 34, 3.4, 0.13, false, Vector3(0, 0.12, 0), 180.0, 0.15, 0.5, Color(1, 1, 1, 1))
	_motes.color = Color(1.0, 0.86, 0.6, 0.55)
	_motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_motes.emission_box_extents = Vector3(16, 5, 16)
	_motes.local_coords = true
	_motes.preprocess = 2.0
	_motes.emitting = true

func _make_particles(node_name: String, amount: int, lifetime: float, mesh_size: float,
		one_shot: bool, gravity: Vector3, spread: float, vel_min: float, vel_max: float,
		color: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = node_name
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = one_shot
	p.explosiveness = 0.92 if one_shot else 0.0
	p.local_coords = false
	p.direction = Vector3(0, 1, 0)
	p.spread = spread
	p.initial_velocity_min = vel_min
	p.initial_velocity_max = vel_max
	p.gravity = gravity
	p.scale_amount_min = 0.55
	p.scale_amount_max = 1.35
	p.color = color
	p.emitting = false
	p.mesh = _particle_mesh(mesh_size)
	add_child(p)
	return p

func _particle_mesh(mesh_size: float) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(mesh_size, mesh_size)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = TexKit.radial()
	mat.albedo_color = Color(1, 1, 1, 1)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = mat
	return quad

func _burst(node: CPUParticles3D, pos: Vector3) -> void:
	node.global_position = pos
	node.restart()
	node.emitting = true

func spark_burst(pos: Vector3, speed: float) -> void:
	var scale_factor := clampf(speed / 20.0, 0.6, 1.6)
	_sparks.scale = Vector3.ONE * scale_factor
	_burst(_sparks, pos)

func dust_burst(pos: Vector3, speed: float) -> void:
	_dust.scale = Vector3.ONE * clampf(speed / 5.0, 0.7, 1.5)
	_burst(_dust, pos)

func boost_burst(pos: Vector3) -> void:
	_burst(_boost, pos)

func finish_burst(pos: Vector3) -> void:
	var finish_pos := pos
	if scene != null and scene.track != null:
		finish_pos = scene.track.point_at(scene.track.finish_s, 0.0, 2.4)
	_burst(_confetti, finish_pos)

func sync_racers(_racers: Array, _track: RaceTrack, _delta: float) -> void:
	if scene != null and scene.player != null:
		var frame: Dictionary = scene.track.frame_at(scene.player.progress_s)
		var up: Vector3 = frame["up"]
		_motes.global_position = scene.player.global_position + up * 3.5
