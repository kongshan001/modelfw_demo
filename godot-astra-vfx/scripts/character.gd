class_name AstraCharacter
extends Node3D

# Original low-poly figures built from primitive meshes (no external assets).
# Two silhouettes: "mage" (teal robe + pointed hat + staff) and "warrior"
# (grey plate + rust pauldrons + sword). Flat-shaded fake lighting lives in
# shaders/char_surface.gdshader, which also blends a molten-fire body state.

const SH_CHAR := preload("res://shaders/char_surface.gdshader")

var kind: String = "mage"
var visual: Node3D
var body_mats: Array[ShaderMaterial] = []
var _shared: Dictionary = {}
var _t: float = 0.0
var _fire: float = 0.0
var _flash: float = 0.0
var _phase: float = 0.0


static func create(kind_name: String) -> AstraCharacter:
	var c := AstraCharacter.new()
	c.kind = kind_name
	c._build()
	return c


func _mat_for(color: Color) -> ShaderMaterial:
	var key := color.to_html()
	if _shared.has(key):
		return _shared[key]
	var m := ShaderMaterial.new()
	m.shader = SH_CHAR
	m.set_shader_parameter("u_base", color)
	_shared[key] = m
	body_mats.append(m)
	return m


func _add(mesh: Mesh, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat_for(color)
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.add_child(mi)
	return mi


func _cyl(top_r: float, bottom_r: float, height: float, segs: int = 8) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bottom_r
	m.height = height
	m.radial_segments = segs
	m.rings = 1
	return m


func _box(sx: float, sy: float, sz: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(sx, sy, sz)
	return b


func _sph(r: float, segs: int = 8) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = maxi(4, segs / 2)
	return s


func _build() -> void:
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	if kind == "warrior":
		_build_warrior()
	else:
		_build_mage()


func _build_mage() -> void:
	var teal := Color(0.16, 0.38, 0.36)
	var teal_light := Color(0.22, 0.50, 0.46)
	var gold := Color(0.82, 0.68, 0.38)
	var skin := Color(0.90, 0.79, 0.64)
	var purple := Color(0.38, 0.22, 0.58)
	var wood := Color(0.46, 0.32, 0.18)
	var cyan := Color(0.45, 0.92, 1.0)

	_add(_cyl(0.20, 0.42, 0.88), Vector3(0, 0.44, 0), teal)
	_add(_cyl(0.43, 0.45, 0.10), Vector3(0, 0.06, 0), gold)
	_add(_cyl(0.21, 0.23, 0.08), Vector3(0, 0.86, 0), gold)
	_add(_cyl(0.16, 0.21, 0.34), Vector3(0, 1.04, 0), teal_light)
	_add(_sph(0.165), Vector3(0, 1.34, 0), skin)
	_add(_cyl(0.0, 0.34, 0.50), Vector3(0, 1.66, 0), purple)
	_add(_cyl(0.30, 0.33, 0.07), Vector3(0, 1.44, 0), gold)
	_add(_sph(0.055, 6), Vector3(0, 1.93, 0), cyan)
	# arms
	_add(_box(0.11, 0.40, 0.11), Vector3(-0.32, 1.06, 0.02), teal_light, Vector3(0, 0, -0.22))
	_add(_box(0.11, 0.40, 0.11), Vector3(0.32, 1.06, 0.02), teal_light, Vector3(0, 0, 0.22))
	_add(_sph(0.075, 6), Vector3(-0.37, 0.86, 0.04), skin)
	_add(_sph(0.075, 6), Vector3(0.37, 0.86, 0.04), skin)
	# scarf
	_add(_box(0.30, 0.08, 0.26), Vector3(0, 1.22, 0), Color(0.72, 0.30, 0.24))
	# staff
	_add(_cyl(0.028, 0.028, 1.55, 6), Vector3(0.50, 0.82, 0.06), wood)
	_add(_sph(0.10, 8), Vector3(0.50, 1.66, 0.06), cyan)
	_add(_cyl(0.05, 0.07, 0.10, 6), Vector3(0.50, 1.53, 0.06), gold)


func _build_warrior() -> void:
	var plate := Color(0.78, 0.80, 0.83)
	var plate_dark := Color(0.55, 0.59, 0.63)
	var rust := Color(0.70, 0.34, 0.24)
	var leather := Color(0.40, 0.29, 0.18)
	var dark := Color(0.12, 0.13, 0.15)
	var crest := Color(0.78, 0.26, 0.18)

	# legs + boots
	_add(_box(0.17, 0.46, 0.20), Vector3(-0.14, 0.30, 0), plate_dark)
	_add(_box(0.17, 0.46, 0.20), Vector3(0.14, 0.30, 0), plate_dark)
	_add(_box(0.19, 0.14, 0.27), Vector3(-0.14, 0.07, 0.03), dark)
	_add(_box(0.19, 0.14, 0.27), Vector3(0.14, 0.07, 0.03), dark)
	# hips / belt
	_add(_box(0.46, 0.16, 0.30), Vector3(0, 0.60, 0), rust)
	_add(_box(0.50, 0.07, 0.33), Vector3(0, 0.70, 0), leather)
	# torso
	_add(_box(0.54, 0.52, 0.34), Vector3(0, 0.98, 0), plate)
	_add(_box(0.20, 0.18, 0.03), Vector3(0, 1.02, 0.18), rust)
	# pauldrons + arms
	_add(_box(0.26, 0.18, 0.32), Vector3(-0.40, 1.22, 0), rust)
	_add(_box(0.26, 0.18, 0.32), Vector3(0.40, 1.22, 0), rust)
	_add(_box(0.14, 0.42, 0.16), Vector3(-0.44, 0.96, 0), plate_dark)
	_add(_box(0.14, 0.42, 0.16), Vector3(0.44, 0.96, 0), plate_dark)
	_add(_box(0.16, 0.14, 0.18), Vector3(-0.44, 0.70, 0), dark)
	_add(_box(0.16, 0.14, 0.18), Vector3(0.44, 0.70, 0), dark)
	# helmet
	_add(_box(0.30, 0.28, 0.30), Vector3(0, 1.40, 0), plate)
	_add(_box(0.22, 0.055, 0.02), Vector3(0, 1.40, 0.16), dark)
	_add(_cyl(0.0, 0.075, 0.26, 6), Vector3(0, 1.66, 0), crest)
	# sword
	_add(_box(0.055, 0.80, 0.025), Vector3(0.60, 1.10, 0.10), plate, Vector3(0, 0, -0.26))
	_add(_box(0.22, 0.06, 0.07), Vector3(0.50, 0.74, 0.10), leather, Vector3(0, 0, -0.26))
	_add(_box(0.05, 0.18, 0.05), Vector3(0.43, 0.63, 0.10), leather, Vector3(0, 0, -0.26))


func tick(dt: float) -> void:
	_t += dt
	if visual == null:
		return
	visual.position.y = sin(_t * 2.1 + _phase) * 0.025
	visual.rotation.y = sin(_t * 0.6 + _phase) * 0.22
	if _fire > 0.001:
		for m in body_mats:
			m.set_shader_parameter("u_time", _t)
		visual.scale = Vector3.ONE * (1.0 + 0.02 * sin(_t * 9.0))
	elif _flash > 0.001:
		visual.scale = Vector3.ONE
	else:
		visual.scale = Vector3.ONE


func set_fire(v: float) -> void:
	_fire = clampf(v, 0.0, 1.0)
	for m in body_mats:
		m.set_shader_parameter("u_fire", _fire)
		m.set_shader_parameter("u_time", _t)


func set_flash(v: float) -> void:
	_flash = clampf(v, 0.0, 1.0)
	for m in body_mats:
		m.set_shader_parameter("u_flash", _flash)


func set_phase(p: float) -> void:
	_phase = p


func reset_look() -> void:
	set_fire(0.0)
	set_flash(0.0)
	if visual != null:
		visual.scale = Vector3.ONE
		visual.position = Vector3.ZERO
		visual.rotation = Vector3.ZERO
