extends Node3D
## 轻量 VFX：拾取爆点 / 打水花 / 金币飘字 / 箭矢 / 冲刺尘土。全部对象池，不新增每帧节点。

var main
var _bursts: Array[CPUParticles3D] = []
var _popups: Array[Label3D] = []
var _rings: Array[MeshInstance3D] = []
var _arrows: Array[MeshInstance3D] = []
var _burst_used: Array[float] = []
var _sphere: SphereMesh
var _torus: TorusMesh
var _arrow_mesh: CylinderMesh


func setup(p_main) -> void:
	main = p_main
	name = "VFX"
	_sphere = SphereMesh.new()
	_sphere.radius = 0.06
	_sphere.height = 0.12
	_torus = TorusMesh.new()
	_torus.inner_radius = 0.55
	_torus.outer_radius = 0.68
	_torus.rings = 24
	_torus.ring_segments = 5
	_arrow_mesh = CylinderMesh.new()
	_arrow_mesh.top_radius = 0.008
	_arrow_mesh.bottom_radius = 0.024
	_arrow_mesh.height = 0.55
	_arrow_mesh.radial_segments = 5
	_build_pools()


func _build_pools() -> void:
	for i in 16:
		var p := CPUParticles3D.new()
		p.name = "Burst%d" % i
		p.amount = 14
		p.lifetime = 0.75
		p.one_shot = true
		p.explosiveness = 0.92
		p.emitting = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.18
		p.direction = Vector3(0, 1, 0)
		p.spread = 180.0
		p.gravity = Vector3(0, -7.0, 0)
		p.initial_velocity_min = 1.2
		p.initial_velocity_max = 3.4
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.2
		p.mesh = _sphere
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		_bursts.append(p)
		_burst_used.append(0.0)

	for i in 12:
		var label := Label3D.new()
		label.name = "Popup%d" % i
		label.font = InnAssets.ui_font()
		label.font_size = 42
		label.pixel_size = 0.0055
		label.outline_size = 9
		label.outline_modulate = Color(0.18, 0.12, 0.08, 0.9)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.visible = false
		label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(label)
		_popups.append(label)

	for i in 8:
		var ring := MeshInstance3D.new()
		ring.name = "Ring%d" % i
		ring.mesh = _torus
		ring.rotation_degrees.x = -90
		var mat := InnMesh.glow_material(Color(0.8, 0.95, 1.0, 0.8), 0.8)
		ring.material_override = mat
		ring.visible = false
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		_rings.append(ring)

	for i in 4:
		var arrow := MeshInstance3D.new()
		arrow.name = "Arrow%d" % i
		arrow.mesh = _arrow_mesh
		arrow.material_override = InnMesh.flat_material(Color("#e8dcc0"))
		arrow.visible = false
		arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(arrow)
		_arrows.append(arrow)


func _free_burst() -> CPUParticles3D:
	var now := Time.get_ticks_msec() / 1000.0
	for i in _bursts.size():
		if not _bursts[i].emitting or now - _burst_used[i] > 1.2:
			return _bursts[i]
	return _bursts[0]


func burst(pos: Vector3, color: Color, count := 14) -> void:
	var p := _free_burst()
	p.position = pos
	p.amount = count
	p.material_override = InnMesh.flat_material(color)
	p.restart()
	p.emitting = true
	var idx := _bursts.find(p)
	if idx >= 0:
		_burst_used[idx] = Time.get_ticks_msec() / 1000.0


func dust(pos: Vector3) -> void:
	var p := _free_burst()
	p.position = pos
	p.amount = 5
	p.lifetime = 0.45
	p.material_override = InnMesh.flat_material(Color("#d8c9a4"))
	p.restart()
	p.emitting = true
	var idx := _bursts.find(p)
	if idx >= 0:
		_burst_used[idx] = Time.get_ticks_msec() / 1000.0


func popup(pos: Vector3, text: String, color: Color) -> void:
	var label: Label3D = null
	for l in _popups:
		if not l.visible:
			label = l
			break
	if label == null:
		label = _popups[0]
	var old: Tween = label.get_meta("tw") if label.has_meta("tw") else null
	if old != null and old.is_valid():
		old.kill()
	label.visible = true
	label.text = text
	label.modulate = color
	label.position = pos
	label.scale = Vector3.ONE
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(label, "position", pos + Vector3(0, 1.0, 0), 0.85).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(label, "modulate:a", 0.0, 0.85).set_delay(0.25)
	tw.tween_callback(func() -> void: label.visible = false)
	label.set_meta("tw", tw)


func splash(pos: Vector3, color := Color(0.8, 0.95, 1.0)) -> void:
	var ring: MeshInstance3D = null
	for r in _rings:
		if not r.visible:
			ring = r
			break
	if ring == null:
		ring = _rings[0]
	var old: Tween = ring.get_meta("tw") if ring.has_meta("tw") else null
	if old != null and old.is_valid():
		old.kill()
	var mat := InnMesh.glow_material(Color(color.r, color.g, color.b, 0.85), 0.85)
	ring.material_override = mat
	ring.visible = true
	ring.position = Vector3(pos.x, 0.05, pos.z)
	ring.scale = Vector3(0.4, 0.4, 0.4)
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(ring, "scale", Vector3(2.6, 2.6, 2.6), 0.7).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.7)
	tw.tween_callback(func() -> void: ring.visible = false)
	ring.set_meta("tw", tw)


func arrow(from: Vector3, to: Vector3) -> void:
	var mi: MeshInstance3D = null
	for a in _arrows:
		if not a.visible:
			mi = a
			break
	if mi == null:
		mi = _arrows[0]
	mi.visible = true
	mi.position = from
	var dir := (to - from)
	if dir.length() > 0.01:
		mi.look_at(to, Vector3.UP)
		mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	var tw := create_tween()
	tw.set_ignore_time_scale(true)
	tw.tween_property(mi, "position", to, 0.22).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: mi.visible = false)
