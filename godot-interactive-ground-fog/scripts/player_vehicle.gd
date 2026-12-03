extends Node3D
## 玩家"雾场作业车"：原创低模（箱体 + 罐体 + 四轮），WASD 驾驶。
## 只做平面运动，不接物理；把位置/速度/交互半径交给雾仿真。

const BOUNDS := 25.0
const YARD_MIN := Vector2(-18.5, -8.6)
const YARD_MAX := Vector2(18.5, 15.0)
const MAX_SPEED := 7.0
const MAX_REVERSE := 3.0
const ACCEL := 7.0
const BRAKE := 10.0
const TURN_RATE := 1.75

var heading := 0.0
var speed := 0.0
var throttle := 0.0
var steer := 0.0
var velocity := Vector3.ZERO
var interact_radius := 2.2
var interact_strength := 1.0

var _body: MeshInstance3D
var _beacon: OmniLight3D
var _headlight: OmniLight3D
var _time := 0.0


func build() -> void:
	var paint := _mat(Color(0.20, 0.50, 0.46), 0.55)
	var cream := _mat(Color(0.80, 0.78, 0.68), 0.65)
	var dark := _mat(Color(0.07, 0.09, 0.09), 0.7)
	var glass := _mat(Color(0.04, 0.09, 0.11), 0.2, 0.35)
	var rust := _mat(Color(0.42, 0.24, 0.14), 0.8)
	var lamp := _emissive(Color(1.0, 0.82, 0.55), 2.6)
	var beacon_mat := _emissive(Color(1.0, 0.40, 0.12), 3.2)

	_body = _box("Body", Vector3(1.9, 0.62, 3.4), Vector3(0.0, 0.72, 0.0), paint)
	_box("Cab", Vector3(1.7, 0.78, 1.2), Vector3(0.0, 1.34, -0.85), cream)
	_box("Windshield", Vector3(1.52, 0.38, 0.06), Vector3(0.0, 1.44, -1.46), glass)
	_box("SideGlassL", Vector3(0.05, 0.34, 0.72), Vector3(-0.86, 1.40, -0.82), glass)
	_box("SideGlassR", Vector3(0.05, 0.34, 0.72), Vector3(0.86, 1.40, -0.82), glass)
	_cyl("Tank", 0.52, 1.55, Vector3(0.0, 1.22, 0.55), cream, Vector3(PI * 0.5, 0.0, 0.0))
	_cyl("TankBandA", 0.545, 0.10, Vector3(0.0, 1.22, 0.05), paint, Vector3(PI * 0.5, 0.0, 0.0))
	_cyl("TankBandB", 0.545, 0.10, Vector3(0.0, 1.22, 1.05), paint, Vector3(PI * 0.5, 0.0, 0.0))
	_box("RearDeck", Vector3(1.86, 0.28, 0.34), Vector3(0.0, 0.98, 1.62), dark)
	_box("SprayBar", Vector3(1.7, 0.10, 0.12), Vector3(0.0, 0.55, 1.68), rust)
	for sx in [-0.62, 0.0, 0.62]:
		_cyl("SprayNozzle", 0.045, 0.22, Vector3(sx, 0.46, 1.70), rust, Vector3(0.0, 0.0, 0.0))
	_box("Bumper", Vector3(2.0, 0.16, 0.18), Vector3(0.0, 0.42, -1.76), dark)
	for x in [-0.55, 0.55]:
		_box("Headlight", Vector3(0.36, 0.18, 0.06), Vector3(x, 0.62, -1.73), lamp)
		_box("TailLight", Vector3(0.26, 0.14, 0.05), Vector3(x, 0.78, 1.72), beacon_mat)
	for i in 4:
		var sx := -1.0 if i % 2 == 0 else 1.0
		var sz := -1.0 if i < 2 else 1.0
		_cyl("Wheel%d" % i, 0.38, 0.26, Vector3(0.98 * sx, 0.38, 1.05 * sz), dark,
				Vector3(0.0, 0.0, PI * 0.5))
	_box("StripeL", Vector3(0.04, 0.16, 2.6), Vector3(-0.96, 0.82, 0.1), cream)
	_box("StripeR", Vector3(0.04, 0.16, 2.6), Vector3(0.96, 0.82, 0.1), cream)
	var beacon := _sphere("Beacon", 0.115, Vector3(0.55, 1.85, -0.85), beacon_mat)
	beacon.scale = Vector3(1.0, 1.2, 1.0)

	_beacon = OmniLight3D.new()
	_beacon.name = "BeaconLight"
	_beacon.position = Vector3(0.55, 2.2, -0.85)
	_beacon.light_color = Color(1.0, 0.42, 0.14)
	_beacon.light_energy = 0.55
	_beacon.omni_range = 4.5
	_beacon.shadow_enabled = false
	add_child(_beacon)

	_headlight = OmniLight3D.new()
	_headlight.name = "Headlight"
	_headlight.position = Vector3(0.0, 0.7, -2.1)
	_headlight.light_color = Color(1.0, 0.86, 0.62)
	_headlight.light_energy = 0.6
	_headlight.omni_range = 7.0
	_headlight.shadow_enabled = false
	add_child(_headlight)

	_build_shadow(Vector3(2.8, 1.0, 4.2))


func _build_shadow(size: Vector3) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(size.x, size.z)
	var mi := MeshInstance3D.new()
	mi.name = "ContactShadow"
	mi.mesh = plane
	# T-20261203-002（artist 交接）：Godot 4 的 PlaneMesh 默认已在 XZ 平面，
	# 原 rotation.x = -90° 会把贴片竖起来，俯视成暗带；删掉旋转才是地面影。
	mi.position.y = 0.015
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/contact_shadow.gdshader")
	mat.set_shader_parameter("u_size", Vector2(size.x, size.z))
	mat.set_shader_parameter("u_strength", 0.40)
	mi.material_override = mat
	add_child(mi)


func _mat(color: Color, rough: float, metallic := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	return m


func _emissive(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


func _box(node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	add_child(mi)
	return mi


func _cyl(node_name: String, radius: float, height: float, pos: Vector3, mat: Material,
		rot: Vector3) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	add_child(mi)
	return mi


func _sphere(node_name: String, radius: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 6
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	add_child(mi)
	return mi


func set_input(p_throttle: float, p_steer: float) -> void:
	throttle = clampf(p_throttle, -1.0, 1.0)
	steer = clampf(p_steer, -1.0, 1.0)


func step(dt: float) -> void:
	_time += dt
	var target_speed := throttle * (MAX_SPEED if throttle >= 0.0 else MAX_REVERSE)
	var rate := ACCEL if absf(target_speed) > absf(speed) else BRAKE
	speed = move_toward(speed, target_speed, rate * dt)
	var grip := clampf(absf(speed) / 2.4, 0.0, 1.0)
	heading += steer * TURN_RATE * grip * dt * signf(speed if absf(speed) > 0.05 else 1.0)
	var forward := Vector3(-sin(heading), 0.0, -cos(heading))
	position += forward * speed * dt
	position.x = clampf(position.x, YARD_MIN.x, YARD_MAX.x)
	position.z = clampf(position.z, YARD_MIN.y, YARD_MAX.y)
	position.y = 0.0
	rotation.y = heading
	velocity = forward * speed
	if _body:
		_body.position.y = 0.72 + sin(_time * 9.0) * 0.006 * clampf(absf(speed), 0.0, 1.0)
	if _beacon:
		var pulse := 0.5 + 0.5 * sin(_time * 5.2)
		_beacon.light_energy = 0.35 + pulse * 0.55
	if _headlight:
		_headlight.light_energy = 0.5 + clampf(absf(speed) / MAX_SPEED, 0.0, 1.0) * 0.25
	interact_strength = clampf(0.35 + absf(speed) / MAX_SPEED * 0.9, 0.0, 1.25)


func get_mover() -> Dictionary:
	return {
		"position": position,
		"velocity": velocity,
		"radius": interact_radius,
		"strength": interact_strength,
	}


func rear_point() -> Vector3:
	var forward := Vector3(-sin(heading), 0.0, -cos(heading))
	return position - forward * 1.9
