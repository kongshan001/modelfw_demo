extends Node3D

# Original low-poly sword guardian built from Godot primitives (no external
# character asset). The sword pivot drives the tip marker used by the procedural
# trail; the ribbon streamer is anchored to the guard.

signal swing_started

const IDLE_Z := -1.02
const IDLE_X := 0.12
const SWING_TOTAL := 0.82

var body: Node3D
var sword_pivot: Node3D
var tip_marker: Marker3D
var ribbon_anchor: Marker3D
var _swing_time := -1.0
var _time := 0.0
var _swing_count := 0


func _ready() -> void:
	_build()


func _process(delta: float) -> void:
	_time += delta
	if body == null:
		return
	body.position.y = sin(_time * 1.4) * 0.018
	if _swing_time >= 0.0:
		_swing_time += delta
		if _swing_time >= SWING_TOTAL:
			_swing_time = -1.0
			sword_pivot.rotation = Vector3(IDLE_X, 0.0, IDLE_Z)
			body.rotation.z = 0.0
		else:
			_apply_swing(_swing_time)


func swing() -> void:
	_swing_time = 0.0
	_swing_count += 1
	_apply_swing(0.0)
	swing_started.emit()


func is_swinging() -> bool:
	return _swing_time >= 0.0


func get_swing_count() -> int:
	return _swing_count


func _apply_swing(t: float) -> void:
	var z := IDLE_Z
	if t < 0.15:
		var u := t / 0.15
		z = lerpf(IDLE_Z, -1.38, smoothstep(0.0, 1.0, u))
	elif t < 0.33:
		var u := (t - 0.15) / 0.18
		z = lerpf(-1.38, 1.34, smoothstep(0.0, 1.0, u))
	else:
		var u := clampf((t - 0.33) / 0.49, 0.0, 1.0)
		z = lerpf(1.34, IDLE_Z, smoothstep(0.0, 1.0, u))
	sword_pivot.rotation = Vector3(IDLE_X + sin(clampf(t / 0.5, 0.0, 1.0) * PI) * 0.34,
		0.0, z)
	body.rotation.z = -0.07 * sin(clampf(t / 0.55, 0.0, 1.0) * PI)


func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	return m


func _add_mesh(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3,
		rot: Vector3 = Vector3.ZERO, scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color)
	mi.position = pos
	mi.rotation = rot
	mi.scale = scale
	parent.add_child(mi)
	return mi


func _build() -> void:
	body = Node3D.new()
	body.name = "GuardianBody"
	add_child(body)

	var robe := CylinderMesh.new()
	robe.top_radius = 0.22
	robe.bottom_radius = 0.46
	robe.height = 0.94
	robe.radial_segments = 10
	robe.rings = 3
	_add_mesh(body, robe, Color("#26304a"), Vector3(0, 0.73, 0))

	var belt := CylinderMesh.new()
	belt.top_radius = 0.255
	belt.bottom_radius = 0.255
	belt.height = 0.10
	belt.radial_segments = 10
	_add_mesh(body, belt, Color("#c9974f"), Vector3(0, 0.95, 0))

	var chest := BoxMesh.new()
	chest.size = Vector3(0.40, 0.30, 0.24)
	_add_mesh(body, chest, Color("#2b3656"), Vector3(0, 1.14, 0))

	var head := SphereMesh.new()
	head.radius = 0.155
	head.height = 0.31
	head.radial_segments = 12
	head.rings = 6
	_add_mesh(body, head, Color("#e9c49b"), Vector3(0, 1.38, 0))

	# eyes (character faces -Z)
	var eye := SphereMesh.new()
	eye.radius = 0.017
	eye.height = 0.034
	eye.radial_segments = 6
	eye.rings = 3
	_add_mesh(body, eye, Color("#161922"), Vector3(-0.055, 1.405, -0.144))
	_add_mesh(body, eye, Color("#161922"), Vector3(0.055, 1.405, -0.144))

	var brim := CylinderMesh.new()
	brim.top_radius = 0.50
	brim.bottom_radius = 0.52
	brim.height = 0.035
	brim.radial_segments = 16
	_add_mesh(body, brim, Color("#b98a4c"), Vector3(0, 1.505, 0))

	var hat := CylinderMesh.new()
	hat.top_radius = 0.02
	hat.bottom_radius = 0.36
	hat.height = 0.22
	hat.radial_segments = 14
	_add_mesh(body, hat, Color("#c79a55"), Vector3(0, 1.63, 0))

	var scarf := BoxMesh.new()
	scarf.size = Vector3(0.40, 0.10, 0.20)
	_add_mesh(body, scarf, Color("#d94f3d"), Vector3(0, 1.245, 0))
	var scarf_tail := BoxMesh.new()
	scarf_tail.size = Vector3(0.12, 0.48, 0.035)
	_add_mesh(body, scarf_tail, Color("#c84433"), Vector3(-0.12, 1.02, 0.16),
		Vector3(-0.25, 0.0, 0.10))

	# arms
	var arm := CylinderMesh.new()
	arm.top_radius = 0.055
	arm.bottom_radius = 0.070
	arm.height = 0.42
	arm.radial_segments = 8
	_add_mesh(body, arm, Color("#26304a"), Vector3(0.27, 1.13, 0.0),
		Vector3(0, 0, -0.9))
	_add_mesh(body, arm, Color("#26304a"), Vector3(-0.28, 1.03, 0.02),
		Vector3(0, 0, 0.55))

	# sword rig
	sword_pivot = Node3D.new()
	sword_pivot.name = "SwordPivot"
	sword_pivot.position = Vector3(0.37, 1.13, 0.03)
	sword_pivot.rotation = Vector3(IDLE_X, 0.0, IDLE_Z)
	body.add_child(sword_pivot)

	var grip := CylinderMesh.new()
	grip.top_radius = 0.030
	grip.bottom_radius = 0.026
	grip.height = 0.22
	grip.radial_segments = 8
	_add_mesh(sword_pivot, grip, Color("#232735"), Vector3(0, -0.04, 0))

	var pommel := SphereMesh.new()
	pommel.radius = 0.04
	pommel.height = 0.08
	pommel.radial_segments = 8
	_add_mesh(sword_pivot, pommel, Color("#f0c46a"), Vector3(0, -0.16, 0))

	var guard := BoxMesh.new()
	guard.size = Vector3(0.28, 0.05, 0.07)
	_add_mesh(sword_pivot, guard, Color("#f0c46a"), Vector3(0, 0.09, 0))

	var blade := BoxMesh.new()
	blade.size = Vector3(0.075, 0.88, 0.022)
	_add_mesh(sword_pivot, blade, Color("#dce9f4"), Vector3(0, 0.56, 0))

	var tip := CylinderMesh.new()
	tip.top_radius = 0.0
	tip.bottom_radius = 0.042
	tip.height = 0.16
	tip.radial_segments = 4
	_add_mesh(sword_pivot, tip, Color("#eef7ff"), Vector3(0, 1.08, 0))

	tip_marker = Marker3D.new()
	tip_marker.name = "BladeTip"
	tip_marker.position = Vector3(0, 1.14, 0)
	sword_pivot.add_child(tip_marker)

	ribbon_anchor = Marker3D.new()
	ribbon_anchor.name = "RibbonAnchor"
	ribbon_anchor.position = Vector3(0.0, 0.06, 0.0)
	sword_pivot.add_child(ribbon_anchor)

	# soft rim on the robe: a slightly larger translucent unshaded copy
	var rim := CylinderMesh.new()
	rim.top_radius = 0.235
	rim.bottom_radius = 0.475
	rim.height = 0.95
	rim.radial_segments = 10
	var rim_mesh := _add_mesh(body, rim, Color(0.35, 0.55, 0.85, 0.10), Vector3(0, 0.73, 0))
	var rim_mat := rim_mesh.material_override as StandardMaterial3D
	rim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rim_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rim_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rim_mesh.scale = Vector3(1.03, 1.0, 1.03)
