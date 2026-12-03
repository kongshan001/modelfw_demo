class_name RainLayer
extends MeshInstance2D

# 屏幕空间雨丝（世界视口 640×360 的 CanvasLayer 中）：
#   复用 GT-R04 的动态 ArrayMesh 思路——每滴 1 个四边形，尾透明头亮，一次 draw call。
#   这里不负责涟漪；main 按雨强定时向 DistortionField 写环。

const MAX_DROPS := 260
const VIEW := Vector2(640.0, 360.0)

var density := 210
var wind := 0.16
var intensity := 0.0
var paused := false

var _pos := PackedVector2Array()
var _vel := PackedFloat32Array()
var _len := PackedFloat32Array()
var _wid := PackedFloat32Array()
var _alpha := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()
var _mesh := ArrayMesh.new()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/rain.gdshader")
	material = mat
	mesh = _mesh
	_rng.seed = 20261204
	_pos.resize(MAX_DROPS)
	_vel.resize(MAX_DROPS)
	_len.resize(MAX_DROPS)
	_wid.resize(MAX_DROPS)
	_alpha.resize(MAX_DROPS)
	for i in MAX_DROPS:
		_respawn(i, true)
	_rebuild()


func _respawn(i: int, anywhere: bool) -> void:
	_pos[i] = Vector2(
		_rng.randf_range(-48.0, VIEW.x + 48.0),
		_rng.randf_range(-VIEW.y, VIEW.y) if anywhere else _rng.randf_range(-80.0, -16.0))
	_vel[i] = _rng.randf_range(620.0, 980.0)
	_len[i] = _rng.randf_range(18.0, 44.0)
	_wid[i] = _rng.randf_range(0.7, 1.4)
	_alpha[i] = _rng.randf_range(0.28, 0.62)


func step(dt: float) -> void:
	if paused or dt <= 0.0 or intensity <= 0.01:
		visible = false
		return
	visible = true
	var spd := 0.75 + 0.45 * intensity
	var drift := wind * 260.0 * spd
	for i in MAX_DROPS:
		var p := _pos[i]
		p.y += _vel[i] * spd * dt
		p.x += drift * dt
		if p.y > VIEW.y + 60.0:
			_respawn(i, false)
			p = _pos[i]
		if p.x < -70.0:
			p.x += VIEW.x + 140.0
		elif p.x > VIEW.x + 70.0:
			p.x -= VIEW.x + 140.0
		_pos[i] = p
	_rebuild()


func _rebuild() -> void:
	if _pos.is_empty():
		return
	var count := mini(clampi(density, 0, MAX_DROPS), _pos.size())
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	verts.resize(count * 4)
	colors.resize(count * 4)
	uvs.resize(count * 4)
	idx.resize(count * 6)
	var dir := Vector2(wind * 0.9, 1.0).normalized()
	var nrm := Vector2(-dir.y, dir.x)
	var head_alpha := (0.24 + 0.56 * intensity)
	for i in count:
		var p := _pos[i]
		var tail := p - dir * _len[i]
		var hn := nrm * (_wid[i] * 0.5)
		var tn := nrm * (_wid[i] * 0.18)
		var v := i * 4
		verts[v] = Vector3(tail.x + tn.x, tail.y + tn.y, 0.0)
		verts[v + 1] = Vector3(tail.x - tn.x, tail.y - tn.y, 0.0)
		verts[v + 2] = Vector3(p.x - hn.x, p.y - hn.y, 0.0)
		verts[v + 3] = Vector3(p.x + hn.x, p.y + hn.y, 0.0)
		var a := _alpha[i] * head_alpha
		var head := Color(0.78, 0.90, 1.0, a)
		var tail_col := Color(0.58, 0.73, 0.92, 0.0)
		colors[v] = tail_col
		colors[v + 1] = tail_col
		colors[v + 2] = head
		colors[v + 3] = head
		uvs[v] = Vector2(0, 0)
		uvs[v + 1] = Vector2(1, 0)
		uvs[v + 2] = Vector2(1, 1)
		uvs[v + 3] = Vector2(0, 1)
		var o := i * 6
		var base := i * 4
		idx[o] = base
		idx[o + 1] = base + 1
		idx[o + 2] = base + 2
		idx[o + 3] = base
		idx[o + 4] = base + 2
		idx[o + 5] = base + 3
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	_mesh.clear_surfaces()
	if count > 0 and intensity > 0.01:
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	visible = count > 0 and intensity > 0.01


func set_intensity(value: float) -> void:
	intensity = clampf(value, 0.0, 1.0)
	visible = intensity > 0.01
	_rebuild()


func set_density(value: int) -> void:
	density = clampi(value, 0, MAX_DROPS)
	_rebuild()


func set_wind(value: float) -> void:
	wind = clampf(value, -0.6, 0.6)
	_rebuild()


func reset() -> void:
	_rng.seed = 20261204
	for i in MAX_DROPS:
		_respawn(i, true)
	_rebuild()


func get_active_count() -> int:
	return clampi(density, 0, MAX_DROPS)


func get_vertex_count() -> int:
	return get_active_count() * 4


func get_draw_call_hint() -> int:
	return 1
