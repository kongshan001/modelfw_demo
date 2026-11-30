class_name TDFx
extends Node3D

# 轻量 VFX 池：火花 / 冲击环 / 光束 / 光晕 / 烟尘全部预分配，运行时只切换可见性与变换。
# 参考 godot-island-defense/scripts/fx.gd 的即时特效做法，本作改为固定池以稳定帧率。

const Art := preload("res://scripts/td_art.gd")

const SPARK_N := 56
const RING_N := 18
const BEAM_N := 24
const GLOW_N := 24
const PUFF_N := 16

var _sparks: Array[MeshInstance3D] = []
var _spark_state: Array[Dictionary] = []
var _rings: Array[MeshInstance3D] = []
var _ring_state: Array[Dictionary] = []
var _beams: Array[MeshInstance3D] = []
var _beam_state: Array[Dictionary] = []
var _glows: Array[MeshInstance3D] = []
var _glow_state: Array[Dictionary] = []
var _puffs: Array[MeshInstance3D] = []
var _puff_state: Array[Dictionary] = []
var _spark_mesh: BoxMesh
var _ring_mesh: ArrayMesh
var _beam_mesh: ArrayMesh
var _quad_mesh: QuadMesh
var _puff_mesh: SphereMesh
var _spark_mats: Dictionary = {}


func _ready() -> void:
	_spark_mesh = BoxMesh.new()
	_spark_mesh.size = Vector3(0.09, 0.09, 0.09)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Art.add_flat_ring(st, Vector3.ZERO, 0.82, 1.0, 48, Color.WHITE, 0.0)
	_ring_mesh = st.commit()
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	Art.add_cyl(st2, Vector3.ZERO, 1.0, 1.0, 1.0, 6, Color.WHITE, Vector3(90, 0, 0))
	_beam_mesh = st2.commit()
	_quad_mesh = QuadMesh.new()
	_quad_mesh.size = Vector2(1, 1)
	_puff_mesh = SphereMesh.new()
	_puff_mesh.radius = 0.25
	_puff_mesh.height = 0.5
	_puff_mesh.radial_segments = 6
	_puff_mesh.rings = 3
	for i in range(SPARK_N):
		var node := MeshInstance3D.new()
		node.mesh = _spark_mesh
		node.visible = false
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_sparks.append(node)
		_spark_state.append({})
	for i in range(RING_N):
		var node := MeshInstance3D.new()
		node.mesh = _ring_mesh
		var mat := _fx_material(true)
		node.material_override = mat
		node.visible = false
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_rings.append(node)
		_ring_state.append({})
	for i in range(BEAM_N):
		var node := MeshInstance3D.new()
		node.mesh = _beam_mesh
		var mat := _fx_material(true)
		node.material_override = mat
		node.visible = false
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_beams.append(node)
		_beam_state.append({})
	for i in range(GLOW_N):
		var node := MeshInstance3D.new()
		node.mesh = _quad_mesh
		var mat := _fx_material(true, true)
		node.material_override = mat
		node.visible = false
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_glows.append(node)
		_glow_state.append({})
	for i in range(PUFF_N):
		var node := MeshInstance3D.new()
		node.mesh = _puff_mesh
		var mat := _fx_material(false)
		node.material_override = mat
		node.visible = false
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_puffs.append(node)
		_puff_state.append({})
	set_process(true)


func _fx_material(additive: bool, billboard: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1, 1, 1, 1)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if billboard:
		mat.albedo_texture = Art.soft_texture()
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.no_depth_test = false
	mat.render_priority = 2
	return mat


func _spark_material(color: Color) -> StandardMaterial3D:
	var key := color.to_html(false)
	if _spark_mats.has(key):
		return _spark_mats[key]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_spark_mats[key] = mat
	return mat


func spark(pos: Vector3, color: Color, count: int = 3, power: float = 2.2) -> void:
	for i in range(count):
		var node := _free_spark()
		if node == null:
			return
		node.visible = true
		node.material_override = _spark_material(color)
		node.position = pos + Vector3(randf_range(-0.16, 0.16), randf_range(0.0, 0.3), randf_range(-0.16, 0.16))
		node.scale = Vector3.ONE * randf_range(0.7, 1.3)
		var idx := _sparks.find(node)
		_spark_state[idx] = {
			"life": 0.35, "max": 0.35,
			"vel": Vector3(randf_range(-power, power), randf_range(0.6, power * 1.2), randf_range(-power, power)),
			"spin": randf_range(-8, 8),
		}


func _free_spark() -> MeshInstance3D:
	for i in range(_sparks.size()):
		if not _sparks[i].visible:
			return _sparks[i]
	return null


func ring(pos: Vector3, color: Color, radius: float, dur: float = 0.5) -> void:
	var node := _free_ring()
	if node == null:
		return
	node.visible = true
	node.position = Vector3(pos.x, pos.y + 0.03, pos.z)
	node.scale = Vector3.ONE * (radius * 0.22)
	var mat := node.material_override as StandardMaterial3D
	mat.albedo_color = Color(color.r, color.g, color.b, 0.85)
	var idx := _rings.find(node)
	_ring_state[idx] = {"life": dur, "max": dur, "radius": radius}


func _free_ring() -> MeshInstance3D:
	for i in range(_rings.size()):
		if not _rings[i].visible:
			return _rings[i]
	return null


func beam(from: Vector3, to: Vector3, color: Color, width: float = 0.075, dur: float = 0.16) -> void:
	var node := _free_beam()
	if node == null:
		return
	node.visible = true
	var mid := (from + to) * 0.5
	var dist := from.distance_to(to)
	node.position = mid
	node.look_at(to, Vector3.UP)
	node.scale = Vector3(width, width, maxf(0.1, dist))
	var mat := node.material_override as StandardMaterial3D
	mat.albedo_color = Color(color.r, color.g, color.b, 0.72)
	var idx := _beams.find(node)
	_beam_state[idx] = {"life": dur, "max": dur}


func _free_beam() -> MeshInstance3D:
	for i in range(_beams.size()):
		if not _beams[i].visible:
			return _beams[i]
	return null


func chain(from: Vector3, targets: Array[Vector3], color: Color) -> void:
	var prev := from
	for i in range(targets.size()):
		var target := targets[i]
		var mid := (prev + target) * 0.5 + Vector3(randf_range(-0.55, 0.55), randf_range(0.15, 0.6), randf_range(-0.55, 0.55))
		beam(prev, mid, color, 0.085, 0.16)
		beam(mid, target, color, 0.07, 0.14)
		glow(target, color, 0.75, 0.2)
		spark(target, color, 2, 1.4)
		prev = target


func glow(pos: Vector3, color: Color, size: float, dur: float = 0.25) -> void:
	var node := _free_glow()
	if node == null:
		return
	node.visible = true
	node.position = pos
	node.scale = Vector3.ONE * size
	var mat := node.material_override as StandardMaterial3D
	mat.albedo_color = Color(color.r, color.g, color.b, 0.55)
	var idx := _glows.find(node)
	_glow_state[idx] = {"life": dur, "max": dur, "size": size}


func _free_glow() -> MeshInstance3D:
	for i in range(_glows.size()):
		if not _glows[i].visible:
			return _glows[i]
	return null


func puff(pos: Vector3, color: Color, count: int = 4, scale_mul: float = 1.0) -> void:
	for i in range(count):
		var node := _free_puff()
		if node == null:
			return
		node.visible = true
		node.position = pos + Vector3(randf_range(-0.25, 0.25), randf_range(0.1, 0.5), randf_range(-0.25, 0.25))
		node.scale = Vector3.ONE * randf_range(0.6, 1.2) * scale_mul
		var mat := node.material_override as StandardMaterial3D
		mat.albedo_color = Color(color.r, color.g, color.b, 0.5)
		var idx := _puffs.find(node)
		_puff_state[idx] = {
			"life": 0.6, "max": 0.6,
			"vel": Vector3(randf_range(-0.4, 0.4), randf_range(0.5, 1.3), randf_range(-0.4, 0.4)),
			"scale": node.scale,
		}


func _free_puff() -> MeshInstance3D:
	for i in range(_puffs.size()):
		if not _puffs[i].visible:
			return _puffs[i]
	return null


func hit(pos: Vector3, color: Color, big: bool = false) -> void:
	spark(pos, color, 3 if big else 2, 2.6 if big else 1.8)
	glow(pos, color, 0.45 if not big else 0.8, 0.16)


func explosion(pos: Vector3, color: Color, radius: float) -> void:
	ring(pos, color, radius, 0.55)
	glow(pos + Vector3(0, 0.4, 0), color, radius * 1.2, 0.3)
	spark(pos + Vector3(0, 0.3, 0), color, 6, 3.4)
	puff(pos + Vector3(0, 0.3, 0), color.darkened(0.45), 3, radius * 0.35)


func frost_burst(pos: Vector3, color: Color, radius: float) -> void:
	ring(pos, color, radius, 0.5)
	glow(pos + Vector3(0, 0.4, 0), color, radius * 0.9, 0.28)
	for i in range(6):
		var a := TAU * float(i) / 6.0 + randf_range(-0.2, 0.2)
		var p := pos + Vector3(cos(a) * radius * 0.55, 0.35, sin(a) * radius * 0.55)
		spark(p, color, 1, 1.2)


func death(pos: Vector3, color: Color, scale_mul: float = 1.0) -> void:
	puff(pos + Vector3(0, 0.3 * scale_mul, 0), color.darkened(0.2), 4, scale_mul)
	spark(pos + Vector3(0, 0.45 * scale_mul, 0), color, 5, 2.2)
	ring(pos, color, 1.2 * scale_mul, 0.4)


func clear_all() -> void:
	for i in range(_sparks.size()):
		_sparks[i].visible = false
		_spark_state[i] = {}
	for i in range(_rings.size()):
		_rings[i].visible = false
		_ring_state[i] = {}
	for i in range(_beams.size()):
		_beams[i].visible = false
		_beam_state[i] = {}
	for i in range(_glows.size()):
		_glows[i].visible = false
		_glow_state[i] = {}
	for i in range(_puffs.size()):
		_puffs[i].visible = false
		_puff_state[i] = {}


func _process(dt: float) -> void:
	for i in range(_sparks.size()):
		if not _sparks[i].visible:
			continue
		var s: Dictionary = _spark_state[i]
		if s.is_empty():
			_sparks[i].visible = false
			continue
		s["life"] = float(s["life"]) - dt
		if float(s["life"]) <= 0.0:
			_sparks[i].visible = false
			_spark_state[i] = {}
			continue
		var vel: Vector3 = s["vel"]
		vel.y -= 7.0 * dt
		s["vel"] = vel
		_sparks[i].position += vel * dt
		_sparks[i].rotation.x += float(s["spin"]) * dt
		var k := clampf(float(s["life"]) / float(s["max"]), 0.0, 1.0)
		_sparks[i].scale = Vector3.ONE * (0.3 + 0.9 * k)
	for i in range(_rings.size()):
		if not _rings[i].visible:
			continue
		var s: Dictionary = _ring_state[i]
		if s.is_empty():
			_rings[i].visible = false
			continue
		s["life"] = float(s["life"]) - dt
		var k := clampf(float(s["life"]) / float(s["max"]), 0.0, 1.0)
		if k <= 0.0:
			_rings[i].visible = false
			_ring_state[i] = {}
			continue
		var radius := float(s["radius"])
		_rings[i].scale = Vector3.ONE * lerpf(radius, radius * 0.35, k)
		var mat := _rings[i].material_override as StandardMaterial3D
		mat.albedo_color.a = 0.8 * k
	for i in range(_beams.size()):
		if not _beams[i].visible:
			continue
		var s: Dictionary = _beam_state[i]
		if s.is_empty():
			_beams[i].visible = false
			continue
		s["life"] = float(s["life"]) - dt
		var k := clampf(float(s["life"]) / float(s["max"]), 0.0, 1.0)
		if k <= 0.0:
			_beams[i].visible = false
			_beam_state[i] = {}
			continue
		var mat := _beams[i].material_override as StandardMaterial3D
		mat.albedo_color.a = k
	for i in range(_glows.size()):
		if not _glows[i].visible:
			continue
		var s: Dictionary = _glow_state[i]
		if s.is_empty():
			_glows[i].visible = false
			continue
		s["life"] = float(s["life"]) - dt
		var k := clampf(float(s["life"]) / float(s["max"]), 0.0, 1.0)
		if k <= 0.0:
			_glows[i].visible = false
			_glow_state[i] = {}
			continue
		_glows[i].scale = Vector3.ONE * float(s["size"]) * (1.25 - 0.25 * k)
		var mat := _glows[i].material_override as StandardMaterial3D
		mat.albedo_color.a = 0.5 * k
	for i in range(_puffs.size()):
		if not _puffs[i].visible:
			continue
		var s: Dictionary = _puff_state[i]
		if s.is_empty():
			_puffs[i].visible = false
			continue
		s["life"] = float(s["life"]) - dt
		var k := clampf(float(s["life"]) / float(s["max"]), 0.0, 1.0)
		if k <= 0.0:
			_puffs[i].visible = false
			_puff_state[i] = {}
			continue
		var vel: Vector3 = s["vel"]
		_puffs[i].position += vel * dt
		_puffs[i].scale = s["scale"] * (1.0 + (1.0 - k) * 1.4)
		var mat := _puffs[i].material_override as StandardMaterial3D
		mat.albedo_color.a = 0.45 * k
