class_name RainField
extends MeshInstance2D

# 相机限定雨：所有雨丝只生成在 limit_rect 内（普通模式=相机视口，
# 全景调试=黄色镜头框，全局对比=整个镇子）。每滴雨头尾都夹在矩形里，
# 相机平移后越界的雨滴立即回收重生成，保证“框外一滴都没有”。

const MAX_DROPS := 1800
const BASE_AREA := 640.0 * 360.0
const TOWN_RECT := Rect2(0.0, 0.0, 1600.0, 960.0)

var limit_rect := Rect2(400.0, 300.0, 640.0, 360.0)
var density := 420
var intensity := 0.9
var wind := 0.3
var speed_scale := 1.0
var length_scale := 1.0
var raining := true
var paused := false

var _pos := PackedVector2Array()
var _spd := PackedFloat32Array()
var _len := PackedFloat32Array()
var _wid := PackedFloat32Array()
var _alp := PackedFloat32Array()
var _near := PackedByteArray()
var _active := 0
var _mesh := ArrayMesh.new()
var _rng := RandomNumberGenerator.new()
var _ready_arrays := false
var _indices := PackedInt32Array()
var _indices_count := -1
var _last_rect := Rect2()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/rain_streak.gdshader")
	material = mat
	mesh = _mesh
	_rng.seed = 20261127
	_init_arrays()


func _init_arrays() -> void:
	if _ready_arrays:
		return
	_ready_arrays = true
	_pos.resize(MAX_DROPS)
	_spd.resize(MAX_DROPS)
	_len.resize(MAX_DROPS)
	_wid.resize(MAX_DROPS)
	_alp.resize(MAX_DROPS)
	_near.resize(MAX_DROPS)
	limit_rect = limit_rect.intersection(TOWN_RECT)
	for i in MAX_DROPS:
		_spawn(i, true)
	_last_rect = limit_rect


func _rain_dir() -> Vector2:
	return Vector2(wind * 0.82, 1.0).normalized()


func _target_count() -> int:
	if not raining or intensity < 0.02:
		return 0
	var area_ratio := limit_rect.get_area() / BASE_AREA
	if area_ratio < 0.03:
		return 0
	var count := int(round(density * area_ratio * (0.35 + 0.65 * clampf(intensity, 0.0, 1.0))))
	return clampi(count, 0, MAX_DROPS)


func _spawn(i: int, anywhere: bool) -> void:
	var rect := limit_rect.intersection(TOWN_RECT)
	var dir := _rain_dir()
	var ln := _rng.randf_range(18.0, 40.0) * length_scale
	var wid := _rng.randf_range(0.85, 1.6) * (1.65 if _rng.randf() < 0.32 else 1.0)
	var pad_x := ln * absf(dir.x) + wid * 2.0 + 2.0
	var min_x := rect.position.x + pad_x
	var max_x := rect.end.x - pad_x
	if max_x <= min_x:
		min_x = rect.get_center().x
		max_x = min_x
	var min_y := rect.position.y + ln * dir.y + 2.0
	var max_y := rect.end.y - 2.0
	if max_y <= min_y:
		min_y = rect.get_center().y
		max_y = min_y
	var y: float
	if anywhere:
		y = _rng.randf_range(min_y, max_y)
	else:
		y = _rng.randf_range(min_y, minf(max_y, min_y + 46.0))
	_pos[i] = Vector2(_rng.randf_range(min_x, max_x), y)
	_spd[i] = _rng.randf_range(660.0, 1040.0)
	_len[i] = ln
	_wid[i] = wid
	_alp[i] = _rng.randf_range(0.42, 0.96)
	_near[i] = 1 if _rng.randf() < 0.32 else 0


func set_limit_rect(rect: Rect2) -> void:
	_init_arrays()
	var r := rect.intersection(TOWN_RECT)
	if r.size.x < 1.0 or r.size.y < 1.0:
		r = Rect2(TOWN_RECT.get_center(), Vector2(2, 2))
	limit_rect = r
	if not limit_rect.is_equal_approx(_last_rect):
		_last_rect = limit_rect
		# 相机移动后，把已经跑到新矩形外的雨滴立即回收
		for i in MAX_DROPS:
			if not _inside_allowed(_pos[i], i):
				_spawn(i, true)


func _inside_allowed(p: Vector2, i: int) -> bool:
	var dir := _rain_dir()
	var pad_x := _len[i] * absf(dir.x) + _wid[i] * 2.0 + 1.5
	var tail := p - dir * _len[i]
	return p.x >= limit_rect.position.x + pad_x - 0.5 and p.x <= limit_rect.end.x - pad_x + 0.5 \
			and tail.y >= limit_rect.position.y - 0.5 and p.y <= limit_rect.end.y + 0.5 \
			and tail.x >= limit_rect.position.x - 0.5 and tail.x <= limit_rect.end.x + 0.5


func step(dt: float) -> void:
	_init_arrays()
	if paused or dt <= 0.0:
		return
	var target := _target_count()
	_active = target
	if target == 0:
		_mesh.clear_surfaces()
		visible = false
		return
	var dir := _rain_dir()
	var move := dir
	for i in target:
		var p := _pos[i] + move * _spd[i] * speed_scale * dt
		_pos[i] = p
		if not _inside_allowed(p, i):
			_spawn(i, false)
	_rebuild(target)


func _rebuild(count: int) -> void:
	if _indices_count != count:
		_indices.resize(count * 6)
		for i in count:
			var b := i * 4
			var o := i * 6
			_indices[o] = b
			_indices[o + 1] = b + 1
			_indices[o + 2] = b + 2
			_indices[o + 3] = b
			_indices[o + 4] = b + 2
			_indices[o + 5] = b + 3
		_indices_count = count
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	verts.resize(count * 4)
	colors.resize(count * 4)
	var dir := _rain_dir()
	var normal := Vector2(-dir.y, dir.x)
	var head_alpha := (0.32 + 0.72 * clampf(intensity, 0.0, 1.0))
	for i in count:
		var p := _pos[i]
		var tail := p - dir * _len[i]
		var w := _wid[i] * (1.0 if _near[i] == 0 else 1.18)
		var n := normal * w * 0.5
		var tn := normal * w * 0.18
		var v := i * 4
		verts[v] = Vector3(tail.x + tn.x, tail.y + tn.y, 0.0)
		verts[v + 1] = Vector3(tail.x - tn.x, tail.y - tn.y, 0.0)
		verts[v + 2] = Vector3(p.x - n.x, p.y - n.y, 0.0)
		verts[v + 3] = Vector3(p.x + n.x, p.y + n.y, 0.0)
		var a := _alp[i] * head_alpha
		if _near[i] == 0:
			a *= 0.80
		var head := Color(0.80, 0.90, 1.0, a)
		var tail_col := Color(0.62, 0.78, 0.95, 0.0)
		colors[v] = tail_col
		colors[v + 1] = tail_col
		colors[v + 2] = head
		colors[v + 3] = head
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	visible = true


func set_density(value: int) -> void:
	density = clampi(value, 60, MAX_DROPS)
	_indices_count = -1


func set_intensity(value: float) -> void:
	intensity = clampf(value, 0.0, 1.5)


func set_wind(value: float) -> void:
	wind = clampf(value, -1.0, 1.0)


func set_speed_scale(value: float) -> void:
	speed_scale = clampf(value, 0.2, 3.0)


func set_length_scale(value: float) -> void:
	length_scale = clampf(value, 0.4, 2.0)


func set_raining(value: bool) -> void:
	raining = value


func reset() -> void:
	_init_arrays()
	_active = 0
	_indices_count = -1
	_mesh.clear_surfaces()
	visible = false
	for i in MAX_DROPS:
		if not _inside_allowed(_pos[i], i):
			_spawn(i, true)


func get_active_count() -> int:
	return _active if visible else 0


func get_vertex_count() -> int:
	return _active * 4 if visible else 0


func get_rain_rect() -> Rect2:
	return limit_rect


func debug_all_inside(rect: Rect2) -> bool:
	for i in _active:
		if not visible:
			return true
		var p := _pos[i]
		var tail := p - _rain_dir() * _len[i]
		if p.x < rect.position.x - 0.6 or p.x > rect.end.x + 0.6:
			return false
		if tail.x < rect.position.x - 0.6 or tail.x > rect.end.x + 0.6:
			return false
		if p.y < rect.position.y - 0.6 or p.y > rect.end.y + 0.6:
			return false
		if tail.y < rect.position.y - 0.6 or tail.y > rect.end.y + 0.6:
			return false
	return true


func debug_count_outside(rect: Rect2) -> int:
	var n := 0
	for i in _active:
		var p := _pos[i]
		var tail := p - _rain_dir() * _len[i]
		if p.x < rect.position.x - 0.6 or p.x > rect.end.x + 0.6 \
				or p.y < rect.position.y - 0.6 or p.y > rect.end.y + 0.6 \
				or tail.x < rect.position.x - 0.6 or tail.x > rect.end.x + 0.6 \
				or tail.y < rect.position.y - 0.6 or tail.y > rect.end.y + 0.6:
			n += 1
	return n


func debug_first_drop() -> Vector2:
	if _active <= 0:
		return Vector2.ZERO
	return _pos[0]
