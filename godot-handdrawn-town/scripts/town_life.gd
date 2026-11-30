class_name TownLife
extends Node3D

## 小镇动态生命：钟楼指针、泡泡炊烟、盘旋飞鸟、喷泉涟漪与水花、水车。
## 全部程序化原创；泡泡烟用两颗球（墨色外壳 + 奶油内芯）做出手绘描边。

const DEG := PI / 180.0

var kit: TownKit
var clock_hands: Array = []
var smoke_sources: Array[Vector3] = []
var fountain_pos := Vector3.ZERO
var waterwheel: Node3D

var _time := 0.0
var _smoke_mm: MultiMeshInstance3D
var _smoke_shell_mm: MultiMeshInstance3D
var _smoke_per_chimney := 7
var _birds: Array = []
var _ripples: Array = []
var _bird_root: Node3D
var _spray: CPUParticles3D


func setup(p_kit: TownKit, host: Node3D, p_clock_hands: Array, p_smoke: Array[Vector3],
		p_fountain: Vector3, p_wheel: Node3D) -> void:
	kit = p_kit
	clock_hands = p_clock_hands
	smoke_sources = p_smoke
	fountain_pos = p_fountain
	waterwheel = p_wheel
	_build_smoke(host)
	_build_birds(host)
	_build_fountain_fx(host)
	_time = 0.0
	_update_clock()
	_update_smoke()
	_update_birds()
	_update_ripples()


func _process(delta: float) -> void:
	_time += delta
	_update_clock()
	_update_smoke()
	_update_birds()
	_update_ripples()
	if waterwheel:
		waterwheel.rotation.x -= 0.85 * delta


func freeze(t: float) -> void:
	set_process(false)
	_time = t
	_update_clock()
	_update_smoke()
	_update_birds()
	_update_ripples()


func _update_clock() -> void:
	for h in clock_hands:
		var pivot: Node3D = h["pivot"]
		pivot.rotation.z = -(float(h["base"]) + float(h["speed"]) * _time)


func _build_smoke(host: Node3D) -> void:
	if smoke_sources.is_empty():
		return
	var count := smoke_sources.size() * _smoke_per_chimney
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 8
	sphere.rings = 4
	var mesh := _flat_mesh(sphere)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count
	mm.mesh = mesh
	_smoke_mm = MultiMeshInstance3D.new()
	_smoke_mm.name = "SmokeBubbles"
	_smoke_mm.multimesh = mm
	_smoke_mm.material_override = kit.mats["smoke"]
	_smoke_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(_smoke_mm)

	var mm2 := MultiMesh.new()
	mm2.transform_format = MultiMesh.TRANSFORM_3D
	mm2.instance_count = count
	mm2.mesh = mesh
	_smoke_shell_mm = MultiMeshInstance3D.new()
	_smoke_shell_mm.name = "SmokeBubbleInk"
	_smoke_shell_mm.multimesh = mm2
	_smoke_shell_mm.material_override = kit.outline_mat
	_smoke_shell_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(_smoke_shell_mm)


func _update_smoke() -> void:
	if _smoke_mm == null:
		return
	var idx := 0
	for c in smoke_sources.size():
		var src: Vector3 = smoke_sources[c]
		for b in _smoke_per_chimney:
			var phase := fmod(_time * 0.15 + float(b) / float(_smoke_per_chimney) + float(c) * 0.33, 1.0)
			var sway := 0.30 * sin(phase * 8.0 + float(c) * 1.7 + float(b) * 0.5)
			var pos := src + Vector3(sway + 0.06 * phase, phase * 3.3, 0.22 * cos(phase * 6.0 + float(b)))
			var grow := 0.15 + 0.24 * smoothstep(0.0, 0.72, phase)
			var pop := 1.0 - smoothstep(0.80, 1.0, phase)
			var s := grow * pop
			_smoke_mm.multimesh.set_instance_transform(idx, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), pos))
			_smoke_shell_mm.multimesh.set_instance_transform(idx, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), pos))
			idx += 1


func _build_birds(host: Node3D) -> void:
	_bird_root = Node3D.new()
	_bird_root.name = "Birds"
	host.add_child(_bird_root)
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color("3c2f28")
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	var body := SphereMesh.new()
	body.radius = 0.09
	body.height = 0.30
	body.radial_segments = 6
	body.rings = 3
	var defs := [
		[Vector3(0, 0, 0.6), 9.0, 15.0, 0.10, 0.3],
		[Vector3(2.0, 0, -1.0), 13.0, 18.0, 0.075, 2.1],
		[Vector3(-3.0, 0, 2.0), 16.0, 13.5, 0.065, 4.0],
		[Vector3(1.0, 0, 4.0), 11.0, 20.5, 0.09, 5.3],
		[Vector3(4.0, 0, 0.0), 18.0, 16.5, 0.055, 1.2],
	]
	for d in defs:
		var bird := Node3D.new()
		bird.scale = Vector3.ONE * 0.58
		var bm := MeshInstance3D.new()
		bm.mesh = body
		bm.material_override = ink
		bm.rotation = Vector3(PI * 0.5, 0, 0)
		bm.scale = Vector3(0.8, 1.0, 1.0)
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bird.add_child(bm)
		var wings: Array = []
		for side in [-1.0, 1.0]:
			var pivot := Node3D.new()
			var wing := MeshInstance3D.new()
			wing.mesh = _wing_mesh(side)
			wing.material_override = ink
			pivot.add_child(wing)
			bird.add_child(pivot)
			wings.append(pivot)
		_bird_root.add_child(bird)
		_birds.append({
			"node": bird, "wings": wings, "center": d[0], "radius": d[1],
			"height": d[2], "speed": d[3], "phase": d[4],
		})


func _wing_mesh(side: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(0.02 * side, 0.0, 0.12)
	var b := Vector3(0.72 * side, 0.05, -0.06)
	var c := Vector3(0.16 * side, 0.0, -0.24)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(c)
	st.add_vertex(b)
	st.add_vertex(a)
	st.generate_normals()
	return st.commit()


func _update_birds() -> void:
	for i in _birds.size():
		var b: Dictionary = _birds[i]
		var a: float = _time * float(b["speed"]) + float(b["phase"])
		var c: Vector3 = b["center"]
		var r: float = b["radius"]
		var pos := c + Vector3(cos(a) * r, float(b["height"]) + 0.7 * sin(_time * 0.55 + a), sin(a) * r)
		var node: Node3D = b["node"]
		node.position = pos
		var tangent := Vector3(-sin(a), 0.0, cos(a))
		node.look_at(pos - tangent, Vector3.UP)
		var flap := sin(_time * 8.0 + float(b["phase"]) * 3.0) * 0.55
		var wings: Array = b["wings"]
		(wings[0] as Node3D).rotation.z = flap
		(wings[1] as Node3D).rotation.z = -flap


func _build_fountain_fx(host: Node3D) -> void:
	var water_y := fountain_pos.y + 0.49
	for i in 4:
		var tm := TorusMesh.new()
		tm.inner_radius = 0.30
		tm.outer_radius = 0.35
		tm.rings = 22
		tm.ring_segments = 4
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.88, 0.96, 0.90, 0.55)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mi := MeshInstance3D.new()
		mi.mesh = tm
		mi.material_override = mat
		mi.position = Vector3(fountain_pos.x, water_y, fountain_pos.z)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(mi)
		_ripples.append({"node": mi, "mat": mat, "offset": float(i) / 4.0})

	# 喷嘴水花
	_spray = CPUParticles3D.new()
	_spray.name = "FountainSpray"
	_spray.amount = 40
	_spray.lifetime = 0.95
	_spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_spray.emission_sphere_radius = 0.08
	_spray.direction = Vector3(0, 1, 0)
	_spray.spread = 32.0
	_spray.initial_velocity_min = 2.2
	_spray.initial_velocity_max = 3.2
	_spray.gravity = Vector3(0, -7.0, 0)
	_spray.scale_amount_min = 0.55
	_spray.scale_amount_max = 1.15
	_spray.local_coords = false
	var drop := SphereMesh.new()
	drop.radius = 0.035
	drop.height = 0.07
	drop.radial_segments = 6
	drop.rings = 3
	var dm := StandardMaterial3D.new()
	dm.albedo_color = Color(0.85, 0.95, 0.92)
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = dm
	_spray.mesh = drop
	_spray.position = fountain_pos + Vector3(0, 1.85, 0)
	_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(_spray)


func _update_ripples() -> void:
	for r in _ripples:
		var mat: StandardMaterial3D = r["mat"]
		var node: Node3D = r["node"]
		var t := fmod(_time * 0.26 + float(r["offset"]), 1.0)
		var s := 0.55 + 2.1 * t
		node.scale = Vector3(s, 1.0, s)
		mat.albedo_color = Color(0.88, 0.96, 0.90, 0.50 * (1.0 - t) * smoothstep(0.0, 0.1, t))


func _flat_mesh(mesh: Mesh) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in mesh.get_surface_count():
		st.append_from(mesh, s, Transform3D.IDENTITY)
	st.deindex()
	st.generate_normals()
	return st.commit()
