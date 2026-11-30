extends CharacterBody3D
# 原创体素机器人「萤」：深色装甲 + 蓝色发光面罩 / 胸灯 / 天线。
# 程序化方块模型（无外部资产），行走摆腿、跳跃收腿、蓝色点光源 + 光晕。

const GROUND_LIGHT_SHADER = preload("res://shaders/ground_light.gdshader")
const SOFT_SHADOW_SHADER = preload("res://shaders/soft_shadow.gdshader")

const WALK_SPEED := 4.2
const RUN_SPEED := 6.4
const ACCEL := 26.0
const FRICTION := 22.0
const JUMP_VELOCITY := 6.1
const GRAVITY := 22.0

var spawn_point := Vector3(0.0, 3.0, 11.6)
var camera_yaw := 0.0
var scripted := false
var scripted_world_dir := Vector3.ZERO

var _model: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _head: Node3D
var _light: OmniLight3D
var _accent: StandardMaterial3D
var _time := 0.0
var _phase := 0.0
var _walk_strength := 0.0
var _frozen := false


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.35
	floor_max_angle = deg_to_rad(52.0)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.66
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position = Vector3(0.0, 0.83, 0.0)
	add_child(shape)
	_build_model()
	rotation.y = 0.0


func _build_model() -> void:
	_model = Node3D.new()
	_model.name = "RobotModel"
	add_child(_model)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.25, 0.30, 0.38)
	steel.metallic = 0.35
	steel.roughness = 0.45
	var steel_mid := StandardMaterial3D.new()
	steel_mid.albedo_color = Color(0.38, 0.44, 0.53)
	steel_mid.metallic = 0.30
	steel_mid.roughness = 0.5
	var joint := StandardMaterial3D.new()
	joint.albedo_color = Color(0.13, 0.16, 0.20)
	joint.metallic = 0.2
	joint.roughness = 0.7
	_accent = StandardMaterial3D.new()
	_accent.albedo_color = Color(0.50, 0.94, 1.0)
	_accent.roughness = 0.22
	_accent.emission_enabled = true
	_accent.emission = Color(0.42, 0.90, 1.0)
	_accent.emission_energy_multiplier = 3.2
	_accent.disable_receive_shadows = true

	# 双腿（髋部枢轴，向 -Y 延伸）
	_left_leg = _pivot(_model, Vector3(-0.19, 0.72, 0.0))
	_right_leg = _pivot(_model, Vector3(0.19, 0.72, 0.0))
	for leg in [_left_leg, _right_leg]:
		_box(leg, Vector3(0.20, 0.52, 0.22), Vector3(0.0, -0.27, 0.0), joint)
		_box(leg, Vector3(0.24, 0.10, 0.34), Vector3(0.0, -0.55, -0.04), steel)
		_box(leg, Vector3(0.16, 0.04, 0.20), Vector3(0.0, -0.60, -0.06), _accent)
		_box(leg, Vector3(0.05, 0.26, 0.03), Vector3(0.0, -0.28, -0.12), _accent)
	# 髋 / 躯干 / 背包
	_box(_model, Vector3(0.52, 0.16, 0.36), Vector3(0.0, 0.72, 0.0), joint)
	_box(_model, Vector3(0.68, 0.70, 0.44), Vector3(0.0, 1.06, 0.0), steel)
	_box(_model, Vector3(0.52, 0.40, 0.06), Vector3(0.0, 1.08, -0.235), steel_mid)
	_box(_model, Vector3(0.42, 0.50, 0.18), Vector3(0.0, 1.10, 0.27), steel_mid)
	_box(_model, Vector3(0.34, 0.07, 0.02), Vector3(0.0, 1.20, -0.272), _accent)
	_box(_model, Vector3(0.06, 0.34, 0.02), Vector3(-0.24, 1.06, -0.272), _accent)
	_box(_model, Vector3(0.06, 0.34, 0.02), Vector3(0.24, 1.06, -0.272), _accent)
	_box(_model, Vector3(0.08, 0.24, 0.03), Vector3(-0.12, 1.12, 0.37), _accent)
	_box(_model, Vector3(0.08, 0.24, 0.03), Vector3(0.12, 1.12, 0.37), _accent)
	# 肩甲 / 双臂
	_box(_model, Vector3(0.22, 0.20, 0.30), Vector3(-0.46, 1.30, 0.0), steel_mid)
	_box(_model, Vector3(0.22, 0.20, 0.30), Vector3(0.46, 1.30, 0.0), steel_mid)
	_box(_model, Vector3(0.24, 0.05, 0.28), Vector3(-0.46, 1.42, 0.0), _accent)
	_box(_model, Vector3(0.24, 0.05, 0.28), Vector3(0.46, 1.42, 0.0), _accent)
	_left_arm = _pivot(_model, Vector3(-0.47, 1.24, 0.0))
	_right_arm = _pivot(_model, Vector3(0.47, 1.24, 0.0))
	for arm in [_left_arm, _right_arm]:
		_box(arm, Vector3(0.16, 0.56, 0.18), Vector3(0.0, -0.28, 0.0), joint)
		_box(arm, Vector3(0.19, 0.16, 0.21), Vector3(0.0, -0.60, 0.0), steel_mid)
	# 头部 / 面罩 / 天线
	_head = _pivot(_model, Vector3(0.0, 1.56, 0.0))
	_box(_head, Vector3(0.52, 0.40, 0.46), Vector3(0.0, 0.02, 0.0), steel)
	_box(_head, Vector3(0.40, 0.10, 0.03), Vector3(0.0, 0.04, -0.24), _accent)
	_box(_head, Vector3(0.06, 0.30, 0.06), Vector3(0.17, 0.33, 0.0), joint)
	_box(_head, Vector3(0.10, 0.10, 0.10), Vector3(0.17, 0.50, 0.0), _accent)
	_box(_head, Vector3(0.34, 0.06, 0.03), Vector3(0.0, -0.14, -0.24), joint)
	# 蓝色点光
	_light = OmniLight3D.new()
	_light.name = "RobotGlow"
	_light.light_color = Color(0.42, 0.78, 1.0)
	_light.light_energy = 1.85
	_light.omni_range = 6.0
	_light.omni_attenuation = 1.35
	_light.shadow_enabled = false
	_light.position = Vector3(0.0, 1.10, 0.0)
	_model.add_child(_light)
	# 蓝色光晕（面向相机的加法方块）
	var halo := MeshInstance3D.new()
	halo.name = "RobotHalo"
	var quad := QuadMesh.new()
	quad.size = Vector2(1.55, 1.55)
	halo.mesh = quad
	halo.material_override = _make_halo_material()
	halo.position = Vector3(0.0, 1.15, 0.0)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_model.add_child(halo)
	# 脚下贴地蓝光 + 软影
	var ground_light := MeshInstance3D.new()
	ground_light.name = "RobotGroundLight"
	var glow_plane := PlaneMesh.new()
	glow_plane.size = Vector2(2.6, 2.6)
	ground_light.mesh = glow_plane
	var glow_mat := ShaderMaterial.new()
	glow_mat.shader = GROUND_LIGHT_SHADER
	glow_mat.set_shader_parameter("tint", Color(0.28, 0.72, 1.0, 0.24))
	ground_light.material_override = glow_mat
	ground_light.position = Vector3(0.0, 0.035, 0.0)
	ground_light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground_light)
	var shadow := MeshInstance3D.new()
	shadow.name = "RobotShadow"
	var shadow_plane := PlaneMesh.new()
	shadow_plane.size = Vector2(1.15, 1.15)
	shadow.mesh = shadow_plane
	var shadow_mat := ShaderMaterial.new()
	shadow_mat.shader = SOFT_SHADOW_SHADER
	shadow_mat.set_shader_parameter("tint", Color(0.004, 0.012, 0.010, 0.55))
	shadow.material_override = shadow_mat
	shadow.position = Vector3(0.0, 0.025, 0.0)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)


func _make_halo_material() -> StandardMaterial3D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.55, 0.80, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.62),
		Color(1.0, 1.0, 1.0, 0.24), Color(1.0, 1.0, 1.0, 0.06),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.42, 0.85, 1.0, 0.55)
	mat.emission_enabled = true
	mat.emission = Color(0.42, 0.84, 1.0)
	mat.emission_energy_multiplier = 1.3
	mat.disable_receive_shadows = true
	return mat


func _pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	mesh.position = pos
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mesh)
	return mesh


func _physics_process(delta: float) -> void:
	_time += delta
	var wish := Vector3.ZERO
	if scripted:
		wish = scripted_world_dir
	else:
		var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if input.length() > 0.05:
			var fwd := Vector3(-sin(camera_yaw), 0.0, -cos(camera_yaw))
			var right := Vector3(cos(camera_yaw), 0.0, -sin(camera_yaw))
			wish = (fwd * -input.y + right * input.x).normalized()
	var running := not scripted and Input.is_action_pressed("sprint")
	var speed := RUN_SPEED if running else WALK_SPEED
	var target := wish * speed
	var rate := ACCEL if wish.length() > 0.05 else FRICTION
	velocity.x = move_toward(velocity.x, target.x, rate * delta)
	velocity.z = move_toward(velocity.z, target.z, rate * delta)
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		if velocity.y < 0.0:
			velocity.y = 0.0
		if not scripted and Input.is_action_just_pressed("jump"):
			velocity.y = JUMP_VELOCITY
	move_and_slide()
	if wish.length() > 0.05:
		var target_yaw := atan2(-wish.x, -wish.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-12.0 * delta))
	if global_position.y < -8.0:
		respawn()
	var planar := Vector2(velocity.x, velocity.z).length()
	_walk_strength = lerp(_walk_strength, clampf(planar / WALK_SPEED, 0.0, 1.3),
			1.0 - exp(-10.0 * delta))
	_phase += delta * (2.0 + planar * 1.9)
	_apply_pose()
	if _light != null:
		_light.light_energy = 1.85 + sin(_time * 3.2) * 0.14
	if _accent != null:
		_accent.emission_energy_multiplier = 3.15 + sin(_time * 2.4) * 0.35


func _apply_pose() -> void:
	var s := _walk_strength
	var swing := sin(_phase)
	var airborne := not is_on_floor()
	var leg_swing := 0.62 * s
	var arm_swing := 0.46 * s
	if airborne:
		_left_leg.rotation.x = -0.34
		_right_leg.rotation.x = 0.42
		_left_arm.rotation.x = 0.55
		_right_arm.rotation.x = -0.25
	else:
		_left_leg.rotation.x = swing * leg_swing
		_right_leg.rotation.x = -swing * leg_swing
		_left_arm.rotation.x = -swing * arm_swing
		_right_arm.rotation.x = swing * arm_swing
	_head.rotation.x = sin(_phase * 2.0) * 0.015 * s
	_model.position.y = absf(sin(_phase)) * 0.028 * s + sin(_time * 1.8) * 0.010
	_model.rotation.x = -0.05 * s


func respawn() -> void:
	global_position = spawn_point
	velocity = Vector3.ZERO
	rotation.y = 0.0
	_walk_strength = 0.0
	_apply_pose()


func set_scripted_world_dir(dir: Vector3) -> void:
	if dir.length() > 0.01:
		scripted = true
		scripted_world_dir = dir.normalized()
	else:
		scripted = false
		scripted_world_dir = Vector3.ZERO


func freeze_pose(phase: float, strength: float) -> void:
	_frozen = true
	set_physics_process(false)
	velocity = Vector3.ZERO
	_phase = phase
	_walk_strength = strength
	_apply_pose()


func unfreeze() -> void:
	_frozen = false
	set_physics_process(true)


func is_frozen() -> bool:
	return _frozen


func planar_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()
