extends Node3D
## 自动巡航的堆场清扫机器人：低模箱体 + 轮组 + 青色灯带。
## 沿路点循环行驶，把速度与半径交给雾仿真，形成持续的拨雾尾流。

var waypoints: Array = []
var speed := 2.6
var heading := 0.0
var velocity := Vector3.ZERO
var interact_radius := 1.55
var _idx := 0
var _time := 0.0
var _spin := 0.0

var _ring: Node3D


func setup(points: Array, p_speed: float) -> void:
	waypoints = points
	speed = p_speed
	if not waypoints.is_empty():
		position = waypoints[0]
		_idx = 1 % waypoints.size()
		var dir0: Vector3 = waypoints[_idx] - waypoints[0]
		if dir0.length() > 0.01:
			heading = atan2(-dir0.x, -dir0.z)


func build() -> void:
	var cream := _mat(Color(0.78, 0.77, 0.68), 0.65)
	var teal := _mat(Color(0.18, 0.44, 0.40), 0.6)
	var dark := _mat(Color(0.07, 0.09, 0.09), 0.7)
	var cyan := _emissive(Color(0.32, 0.92, 0.86), 2.0)
	var amber := _emissive(Color(1.0, 0.55, 0.20), 2.4)

	_box("Hull", Vector3(1.28, 0.34, 1.28), Vector3(0.0, 0.46, 0.0), cream)
	_box("Deck", Vector3(0.92, 0.20, 0.92), Vector3(0.0, 0.72, 0.0), teal)
	_box("Bumper", Vector3(1.34, 0.14, 0.12), Vector3(0.0, 0.34, -0.68), dark)
	_box("LightBar", Vector3(0.62, 0.09, 0.05), Vector3(0.0, 0.53, -0.66), cyan)
	_box("TailBar", Vector3(0.42, 0.08, 0.05), Vector3(0.0, 0.53, 0.66), amber)
	for i in 4:
		var sx := -0.44 if i % 2 == 0 else 0.44
		var sz := -0.42 if i < 2 else 0.42
		_cyl("Wheel%d" % i, 0.20, 0.16, Vector3(sx, 0.22, sz), dark, Vector3(0.0, 0.0, PI * 0.5))

	_ring = Node3D.new()
	_ring.name = "Antenna"
	_ring.position = Vector3(0.0, 0.92, 0.0)
	add_child(_ring)
	_cyl("AntennaMast", 0.025, 0.44, Vector3(0.0, 0.22, 0.0), dark, Vector3.ZERO, _ring)
	var tip := _sphere("AntennaTip", 0.055, Vector3(0.0, 0.46, 0.0), cyan, _ring)
	tip.scale = Vector3(1.0, 1.0, 1.0)

	_build_shadow()


func _build_shadow() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.1, 2.1)
	var mi := MeshInstance3D.new()
	mi.name = "ContactShadow"
	mi.mesh = plane
	# T-20261203-002（artist 交接）：PlaneMesh 默认已在 XZ 平面，删掉多余的 −90° 旋转。
	mi.position.y = 0.014
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/contact_shadow.gdshader")
	mat.set_shader_parameter("u_size", Vector2(2.1, 2.1))
	mat.set_shader_parameter("u_strength", 0.34)
	mi.material_override = mat
	add_child(mi)


func _mat(color: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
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
		rot: Vector3, parent: Node3D = self) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _sphere(node_name: String, radius: float, pos: Vector3, mat: Material,
		parent: Node3D = self) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 5
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func step(dt: float) -> void:
	_time += dt
	if waypoints.size() < 2:
		return
	var target: Vector3 = waypoints[_idx]
	var to: Vector3 = target - position
	to.y = 0.0
	var dist: float = to.length()
	if dist < 0.9:
		_idx = (_idx + 1) % waypoints.size()
		target = waypoints[_idx]
		to = target - position
		to.y = 0.0
		dist = to.length()
	var dir: Vector3 = to / maxf(dist, 0.001)
	var desired := atan2(-dir.x, -dir.z)
	heading = lerp_angle(heading, desired, clampf(dt * 3.4, 0.0, 1.0))
	var slow := clampf(dist / 2.0, 0.25, 1.0)
	velocity = Vector3(-sin(heading), 0.0, -cos(heading)) * speed * slow
	position += velocity * dt
	position.x = clampf(position.x, -18.2, 18.2)
	position.z = clampf(position.z, -8.4, 14.8)
	position.y = 0.0
	rotation.y = heading
	_spin += dt * 1.7
	if _ring:
		_ring.rotation.y = _spin


func get_mover() -> Dictionary:
	return {
		"position": position,
		"velocity": velocity,
		"radius": interact_radius,
		"strength": clampf(0.45 + velocity.length() / maxf(speed, 0.01) * 0.55, 0.0, 1.0),
	}


func rear_point() -> Vector3:
	var forward := Vector3(-sin(heading), 0.0, -cos(heading))
	return position - forward * 0.8
