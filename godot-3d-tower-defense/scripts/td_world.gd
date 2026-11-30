class_name TDWorld
extends Node3D

# 战场构建：环形路径、9 个圆台建造位、低模岛屿、装饰、火盆、终点隘口、出生门与相机。
# 路径由 Curve3D 平滑后按弧长采样；敌人只读采样表，不依赖物理/导航。

const D := preload("res://scripts/td_data.gd")
const Art := preload("res://scripts/td_art.gd")
const CamRig := preload("res://scripts/td_camera.gd")

var camera_rig: Node3D
var path_points := PackedVector3Array()
var path_cum := PackedFloat32Array()
var path_total := 0.0
var pad_nodes: Array[Node3D] = []
var pad_markers: Array[Node3D] = []
var braziers: Array[Vector3] = []
var gate: Node3D
var gate_core: MeshInstance3D
var gate_glow: MeshInstance3D
var gate_glow_mat: StandardMaterial3D
var portal: Node3D
var range_ring: MeshInstance3D
var target_ring: MeshInstance3D
var _flame_mm: MultiMeshInstance3D
var _ember_mm: MultiMeshInstance3D
var _flame_base: Array[Vector3] = []
var _ember_pos: Array[Vector3] = []
var _ember_speed: Array[float] = []
var _ember_phase: Array[float] = []
var _anim_t := 0.0
var _flame_t := 0.0
var _ui_time := 0.0


func _ready() -> void:
	_build_path()
	_build_visuals()
	_build_camera()
	_build_flames()
	set_process(true)


func _build_path() -> void:
	var curve := Curve3D.new()
	curve.bake_interval = 0.4
	var n := D.PATH_CONTROL.size()
	for i in range(n):
		var p := D.PATH_CONTROL[i]
		var pos := Vector3(p.x, D.PATH_Y, p.y)
		var prev := D.PATH_CONTROL[maxi(0, i - 1)]
		var next := D.PATH_CONTROL[mini(n - 1, i + 1)]
		var dir2 := (next - prev) * 0.24
		var dir := Vector3(dir2.x, 0.0, dir2.y)
		curve.add_point(pos, -dir, dir)
	path_points = curve.get_baked_points()
	path_cum.resize(path_points.size())
	path_cum[0] = 0.0
	for i in range(1, path_points.size()):
		path_cum[i] = path_cum[i - 1] + path_points[i - 1].distance_to(path_points[i])
	path_total = path_cum[path_cum.size() - 1]


func pos_at(dist: float) -> Vector3:
	if path_points.is_empty():
		return Vector3.ZERO
	var d := clampf(dist, 0.0, path_total)
	var i := _segment_index(d)
	var seg := maxf(0.001, path_cum[i + 1] - path_cum[i])
	var t := (d - path_cum[i]) / seg
	return path_points[i].lerp(path_points[i + 1], t)


func dir_at(dist: float) -> Vector3:
	if path_points.size() < 2:
		return Vector3.FORWARD
	var d := clampf(dist, 0.0, path_total)
	var i := _segment_index(d)
	var dir := path_points[i + 1] - path_points[i]
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		return Vector3.FORWARD
	return dir.normalized()


func _segment_index(d: float) -> int:
	var lo := 0
	var hi := path_cum.size() - 1
	while lo < hi - 1:
		var mid := int((lo + hi) / 2)
		if path_cum[mid] <= d:
			lo = mid
		else:
			hi = mid
	return clampi(lo, 0, path_cum.size() - 2)


func nearest_path_distance(world_pos: Vector3) -> float:
	var best := 0.0
	var best_d := 1e12
	for i in range(0, path_points.size(), 2):
		var d := path_points[i].distance_squared_to(world_pos)
		if d < best_d:
			best_d = d
			best = path_cum[i]
	return best


func distance_to_path_xz(world_pos: Vector3) -> float:
	var best := 1e12
	for i in range(0, path_points.size(), 2):
		var v := path_points[i] - world_pos
		v.y = 0.0
		best = minf(best, v.length())
	return best


func _build_visuals() -> void:
	add_child(Art.build_backdrop())
	add_child(Art.build_island())
	add_child(Art.build_path(path_points))
	add_child(Art.build_water(Vector3(-3.2, 0, 3.2), 2.5))
	# 建造位
	var pad_mesh := Art.build_pad_base()
	var marker_mesh := Art.build_pad_marker()
	for i in range(D.PAD_POSITIONS.size()):
		var pp: Vector2 = D.PAD_POSITIONS[i]
		var pad := Node3D.new()
		pad.name = "Pad%d" % i
		pad.position = Vector3(pp.x, 0, pp.y)
		var base := MeshInstance3D.new()
		base.mesh = pad_mesh
		base.material_override = Art.body_material()
		base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pad.add_child(base)
		var marker := MeshInstance3D.new()
		marker.mesh = marker_mesh
		marker.material_override = Art.body_material()
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pad.add_child(marker)
		add_child(pad)
		pad_nodes.append(pad)
		pad_markers.append(marker)
	# 火盆位置：沿路径左右交错
	var count := 10
	for i in range(count):
		var frac := 0.045 + 0.098 * float(i)
		var d := path_total * frac
		var p := pos_at(d)
		var dir := dir_at(d)
		var left := Vector3(-dir.z, 0, dir.x)
		var side := 1.0 if i % 2 == 0 else -1.0
		var bp := p + left * (3.55 * side)
		var tries := 0
		while _too_close_to_pad(bp) and tries < 5:
			bp += left * (0.8 * side)
			tries += 1
		braziers.append(bp)
	# 隘口两侧火盆
	braziers.append(Vector3(D.GATE_POS.x - 3.2, 0, D.GATE_POS.y - 2.4))
	braziers.append(Vector3(D.GATE_POS.x + 3.2, 0, D.GATE_POS.y - 2.4))
	# 装饰（含火盆立柱）
	add_child(Art.build_props(path_points, braziers))
	# 终点隘口
	gate = Art.build_gate()
	var end_dir := dir_at(path_total - 0.5)
	gate.position = Vector3(D.GATE_POS.x, 0, D.GATE_POS.y)
	gate.rotation.y = atan2(end_dir.x, end_dir.z)
	add_child(gate)
	gate_core = gate.get_meta("core") as MeshInstance3D
	gate_glow = gate.get_meta("glow") as MeshInstance3D
	gate_glow_mat = StandardMaterial3D.new()
	gate_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gate_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gate_glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gate_glow_mat.albedo_texture = Art.soft_texture()
	gate_glow_mat.albedo_color = Color(D.C_CYAN.r, D.C_CYAN.g, D.C_CYAN.b, 0.22)
	gate_glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	gate_glow_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	gate_glow.material_override = gate_glow_mat
	# 出生门
	portal = Art.build_portal()
	var start_dir := dir_at(0.5)
	portal.position = Vector3(D.SPAWN_POS.x, 0, D.SPAWN_POS.y)
	portal.rotation.y = atan2(-start_dir.x, -start_dir.z)
	add_child(portal)
	# 远景月光（加法光晕，不参与玩法）
	var moon := MeshInstance3D.new()
	var mq := QuadMesh.new()
	mq.size = Vector2(1, 1)
	moon.mesh = mq
	moon.material_override = Art.glow_material(Color(0.95, 0.72, 0.42, 0.16))
	moon.position = Vector3(-42, 28, -58)
	moon.scale = Vector3.ONE * 30.0
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(moon)
	var moon_core := MeshInstance3D.new()
	moon_core.mesh = mq
	moon_core.material_override = Art.glow_material(Color(1.0, 0.86, 0.6, 0.45))
	moon_core.position = Vector3(-42, 28, -57.9)
	moon_core.scale = Vector3.ONE * 8.0
	moon_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(moon_core)
	# 选中/射程圈
	range_ring = Art.build_range_ring()
	range_ring.position = Vector3(0, 0.5, 0)
	range_ring.visible = false
	add_child(range_ring)
	target_ring = Art.build_target_ring()
	target_ring.position = Vector3(0, 0.48, 0)
	target_ring.visible = false
	add_child(target_ring)


func _too_close_to_pad(p: Vector3) -> bool:
	for pp in D.PAD_POSITIONS:
		var v := Vector2(p.x, p.z) - pp
		if v.length() < D.PAD_RADIUS + 1.1:
			return true
	return false


func _build_camera() -> void:
	camera_rig = CamRig.new()
	add_child(camera_rig)
	camera_rig.set_camera(Vector3(0.0, 0.6, 0.8), 51.0, -4.0)


func _build_flames() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	_flame_mm = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var per := 3
	mm.instance_count = braziers.size() * per
	_flame_mm.multimesh = mm
	var fmat := Art.additive_quad_material()
	_flame_mm.material_override = fmat
	_flame_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flame_mm)
	for i in range(braziers.size()):
		_flame_base.append(braziers[i])
	# 漂浮余烬
	_ember_mm = MultiMeshInstance3D.new()
	var em := MultiMesh.new()
	em.transform_format = MultiMesh.TRANSFORM_3D
	em.use_colors = true
	em.instance_count = 84
	_ember_mm.multimesh = em
	var emat := Art.additive_quad_material()
	_ember_mm.material_override = emat
	_ember_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ember_mm)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77119
	for i in range(84):
		_ember_pos.append(Vector3(rng.randf_range(-26, 26), rng.randf_range(0.3, 4.5), rng.randf_range(-20, 20)))
		_ember_speed.append(rng.randf_range(0.25, 0.75))
		_ember_phase.append(rng.randf() * TAU)
	_update_ambient(0.0)


func _process(delta: float) -> void:
	_anim_t += delta
	_flame_t += delta
	if _flame_t >= 0.07:
		_flame_t = 0.0
		_update_ambient(delta)
	if target_ring != null and target_ring.visible:
		target_ring.rotation.y += delta * 0.45


func _update_ambient(_delta: float) -> void:
	var cam_basis: Basis = camera_rig.camera.global_transform.basis if camera_rig != null and camera_rig.camera != null else Basis.IDENTITY
	var right := Vector3(cam_basis.x.x, 0, cam_basis.x.z)
	if right.length_squared() < 0.01:
		right = Vector3.RIGHT
	right = right.normalized()
	var up := Vector3.UP
	var binormal := right.cross(up).normalized()
	var tt := _anim_t
	var fi := 0
	for i in range(braziers.size()):
		var b := _flame_base[i]
		var flick := 1.0 + 0.12 * sin(tt * 9.0 + float(i) * 1.7) + 0.06 * sin(tt * 23.0 + float(i))
		var p := b + Vector3(0, 1.28, 0)
		# 外焰
		var s1 := Vector3(0.55, 1.35 * flick, 1.0)
		_flame_mm.multimesh.set_instance_transform(fi, Transform3D(Basis(right * s1.x, up * s1.y, binormal), p))
		_flame_mm.multimesh.set_instance_color(fi, Color(1.0, 0.42, 0.12, 0.85))
		fi += 1
		# 内焰
		var s2 := Vector3(0.28, 0.78 * flick, 1.0)
		_flame_mm.multimesh.set_instance_transform(fi, Transform3D(Basis(right * s2.x, up * s2.y, binormal), p + Vector3(0, 0.1, 0)))
		_flame_mm.multimesh.set_instance_color(fi, Color(1.0, 0.82, 0.35, 0.95))
		fi += 1
		# 大光晕
		var s3 := Vector3(2.2, 2.2, 1.0)
		_flame_mm.multimesh.set_instance_transform(fi, Transform3D(Basis(right * s3.x, up * s3.y, binormal), p + Vector3(0, 0.1, 0)))
		_flame_mm.multimesh.set_instance_color(fi, Color(1.0, 0.45, 0.18, 0.16))
		fi += 1
	# 余烬
	for i in range(_ember_pos.size()):
		var e := _ember_pos[i]
		e.y += _ember_speed[i] * 0.07
		e.x += sin(tt * 0.8 + _ember_phase[i]) * 0.012
		if e.y > 5.4:
			e.y = 0.25
			e.x = fposmod(e.x + 13.0, 52.0) - 26.0
			e.z = fposmod(e.z + 7.0, 40.0) - 20.0
		_ember_pos[i] = e
		var size := 0.09 + 0.05 * sin(tt * 4.0 + _ember_phase[i])
		_ember_mm.multimesh.set_instance_transform(i, Transform3D(Basis(right * size, up * size, binormal), e))
		var warm := 0.7 + 0.3 * sin(tt * 2.0 + _ember_phase[i])
		_ember_mm.multimesh.set_instance_color(i, Color(1.0, 0.55 * warm + 0.2, 0.18, 0.5))


func set_pad_built(index: int, built: bool) -> void:
	if index >= 0 and index < pad_markers.size():
		pad_markers[index].visible = not built


func pad_world_pos(index: int) -> Vector3:
	if index < 0 or index >= pad_nodes.size():
		return Vector3.ZERO
	return pad_nodes[index].global_position


func show_selection(pad_index: int, range_value: float, range_color: Color) -> void:
	if pad_index < 0 or pad_index >= pad_nodes.size():
		hide_selection()
		return
	var p := pad_nodes[pad_index].global_position
	target_ring.visible = true
	target_ring.position = Vector3(p.x, 0.48, p.z)
	target_ring.scale = Vector3.ONE * (D.PAD_RADIUS * 1.02)
	if range_value > 0.0:
		range_ring.visible = true
		range_ring.position = Vector3(p.x, 0.52, p.z)
		range_ring.scale = Vector3.ONE * range_value
		range_ring.material_override = Art.ring_material(Color(range_color.r, range_color.g, range_color.b, 0.82))
	else:
		range_ring.visible = false


func hide_selection() -> void:
	if target_ring != null:
		target_ring.visible = false
	if range_ring != null:
		range_ring.visible = false


func set_lives_ratio(ratio: float) -> void:
	var r := clampf(ratio, 0.0, 1.0)
	var col := D.C_CYAN.lerp(D.C_RED, 1.0 - r)
	if gate_core != null and gate_core.material_override is StandardMaterial3D:
		var mat := gate_core.material_override as StandardMaterial3D
		mat.albedo_color = col
	if gate_glow_mat != null:
		gate_glow_mat.albedo_color = Color(col.r, col.g, col.b, 0.1 + 0.16 * r)
	if gate_glow != null:
		gate_glow.scale = Vector3.ONE * (0.75 + 0.35 * r)


func screen_to_ground(screen_pos: Vector2) -> Vector3:
	return camera_rig.screen_to_ground(screen_pos)


func world_to_screen(pos: Vector3) -> Vector2:
	return camera_rig.world_to_screen(pos)


func shake(amount: float) -> void:
	camera_rig.shake(amount)


func pan_pixels(relative: Vector2) -> void:
	camera_rig.pan_pixels(relative)


func zoom_step(steps: float) -> void:
	camera_rig.zoom_step(steps)


func rotate_by(deg: float) -> void:
	camera_rig.rotate_by(deg)


func focus_pad(index: int) -> void:
	if index >= 0 and index < pad_nodes.size():
		camera_rig.target_pivot = Vector3(pad_nodes[index].position.x, 0.6, pad_nodes[index].position.z)


func pan_axis(input_vector: Vector2, dt: float) -> void:
	camera_rig.pan_axis(input_vector, dt)


func set_camera(pivot_pos: Vector3, zoom_value: float, yaw_value: float = -4.0) -> void:
	camera_rig.set_camera(pivot_pos, zoom_value, yaw_value)


func current_speed_scale() -> float:
	return 1.0
