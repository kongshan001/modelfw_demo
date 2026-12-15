class_name RippleField
extends MultiMeshInstance2D
# 点击 / 雨滴涟漪环：64 实例 MultiMesh（1 draw call），双环 shader + 实例色透明度。

const POOL := 64

var _active := PackedByteArray()
var _pos := PackedVector2Array()
var _age := PackedFloat32Array()
var _life := PackedFloat32Array()
var _size := PackedFloat32Array()
var _amp := PackedFloat32Array()
var _rot := PackedFloat32Array()
var _spawn_accum := 0.0
var _rng := RandomNumberGenerator.new()
var _mat: ShaderMaterial
var water_pts := PackedVector2Array()
var total_spawned := 0


func setup(ring_image: Image) -> void:
	texture = ImageTexture.create_from_image(ring_image)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	mm.mesh = quad
	mm.instance_count = POOL
	multimesh = mm
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/ripple.gdshader")
	material = _mat
	_rng.seed = 20261215
	_active.resize(POOL)
	_pos.resize(POOL)
	_age.resize(POOL)
	_life.resize(POOL)
	_size.resize(POOL)
	_amp.resize(POOL)
	_rot.resize(POOL)
	_active.fill(0)
	total_spawned = 0
	_zero_all()


func _zero_all() -> void:
	for i in POOL:
		multimesh.set_instance_transform_2d(i, Transform2D(0.0, Vector2(0.0001, 0.0001), 0.0, Vector2.ZERO))
		multimesh.set_instance_color(i, Color(1.0, 1.0, 1.0, 0.0))


func clear() -> void:
	_active.fill(0)
	_spawn_accum = 0.0
	_zero_all()


func set_water_points(pts: PackedVector2Array) -> void:
	water_pts = pts


func active_count() -> int:
	var c := 0
	for i in POOL:
		if _active[i] != 0:
			c += 1
	return c


func spawn(pos: Vector2, size: float = 64.0, life: float = 1.35, amp: float = 0.8) -> int:
	var idx := -1
	for i in POOL:
		if _active[i] == 0:
			idx = i
			break
	if idx < 0:
		var oldest := -1.0
		for i in POOL:
			var t := _age[i] / maxf(_life[i], 0.01)
			if t > oldest:
				oldest = t
				idx = i
	_active[idx] = 1
	_pos[idx] = pos
	_age[idx] = 0.0
	_life[idx] = life
	_size[idx] = size
	_amp[idx] = amp
	_rot[idx] = _rng.randf_range(-0.4, 0.4)
	total_spawned += 1
	return idx


func rain(dt: float, intensity: float) -> int:
	if intensity <= 0.01 or water_pts.is_empty():
		return 0
	_spawn_accum += dt * intensity * 16.0
	var spawned := 0
	while _spawn_accum >= 1.0 and spawned < 4:
		_spawn_accum -= 1.0
		var p: Vector2 = water_pts[_rng.randi_range(0, water_pts.size() - 1)]
		p += Vector2(_rng.randf_range(-14.0, 14.0), _rng.randf_range(-10.0, 10.0))
		spawn(p, _rng.randf_range(34.0, 66.0), _rng.randf_range(1.0, 1.7), _rng.randf_range(0.45, 0.85))
		spawned += 1
	return spawned


func step(dt: float) -> void:
	for i in POOL:
		if _active[i] == 0:
			continue
		_age[i] += dt
		var t := _age[i] / maxf(_life[i], 0.01)
		if t >= 1.0:
			_active[i] = 0
			multimesh.set_instance_transform_2d(i, Transform2D(0.0, Vector2(0.0001, 0.0001), 0.0, Vector2.ZERO))
			multimesh.set_instance_color(i, Color(1.0, 1.0, 1.0, 0.0))
			continue
		var grow := 1.0 - pow(1.0 - t, 2.2)
		var s: float = _size[i] * (0.22 + 0.78 * grow)
		var alpha: float = sin(PI * t) * 0.0 + pow(sin(PI * t), 0.7) * _amp[i]
		var tr := Transform2D(_rot[i], Vector2(s, s), 0.0, _pos[i])
		multimesh.set_instance_transform_2d(i, tr)
		multimesh.set_instance_color(i, Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0)))
