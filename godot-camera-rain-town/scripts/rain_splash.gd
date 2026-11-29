class_name RainSplash
extends Node2D

# 地面水花 + 积水涟漪。全部只在雨区矩形（∩ 当前可见区域）内生成；
# 水花 0.32s，小水冠；涟漪 0.6s 直径扩到 1.2×（对照参考帧 30s 的规则）。

const BASE_AREA := 640.0 * 360.0
const TOWN_RECT := Rect2(0.0, 0.0, 1600.0, 960.0)
const MAX_EFFECTS := 300
const SPLASH_RATE := 112.0
const RIPPLE_RATE := 34.0

var enabled := true
var paused := false
var intensity := 0.9
var raining := true

var _pos: Array[Vector2] = []
var _age: Array[float] = []
var _life: Array[float] = []
var _kind: Array[int] = []      # 0 = 水花, 1 = 积水涟漪
var _size: Array[float] = []
var _rng := RandomNumberGenerator.new()
var _splash_tex: ImageTexture
var _ripple_tex: ImageTexture
var _splash_acc := 0.0
var _ripple_acc := 0.0
var _spawned_total := 0

const SPLASH_FRAME := Vector2i(16, 12)
const RIPPLE_FRAME := Vector2i(28, 20)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.seed = 20261127
	_splash_tex = _make_splash_atlas()
	_ripple_tex = _make_ripple_atlas()


func step(dt: float, rain_rect: Rect2, view_rect: Rect2, intensity_value: float,
		raining_value: bool, wet_field: WetField, puddle: PuddleField) -> void:
	if paused or dt <= 0.0:
		return
	intensity = intensity_value
	raining = raining_value
	var rect := rain_rect.intersection(view_rect).intersection(TOWN_RECT)
	var active_rain := raining and intensity > 0.02 and rect.size.x > 2.0 and rect.size.y > 2.0
	var area_scale := clampf(rect.get_area() / BASE_AREA, 0.08, 8.0)
	if enabled and active_rain:
		_splash_acc += dt * SPLASH_RATE * intensity * area_scale
		while _splash_acc >= 1.0:
			_splash_acc -= 1.0
			if _age.size() < MAX_EFFECTS:
				_spawn(0, _rand_point(rect), 0.30 + _rng.randf() * 0.10)
		_ripple_acc += dt * RIPPLE_RATE * intensity * area_scale
		while _ripple_acc >= 1.0:
			_ripple_acc -= 1.0
			if _age.size() < MAX_EFFECTS:
				var p := _find_puddle_point(rect, wet_field, puddle)
				if p.x >= 0.0:
					_spawn(1, p, 0.60)
	else:
		_splash_acc = 0.0
		_ripple_acc = 0.0

	var i := _age.size() - 1
	while i >= 0:
		_age[i] += dt
		if _age[i] >= _life[i]:
			_age.remove_at(i)
			_pos.remove_at(i)
			_life.remove_at(i)
			_kind.remove_at(i)
			_size.remove_at(i)
		i -= 1
	queue_redraw()


func _rand_point(rect: Rect2) -> Vector2:
	return Vector2(_rng.randf_range(rect.position.x + 1.0, rect.end.x - 1.0),
			_rng.randf_range(rect.position.y + 1.0, rect.end.y - 1.0))


func _find_puddle_point(rect: Rect2, wet_field: WetField, puddle: PuddleField) -> Vector2:
	for _attempt in 8:
		var p := _rand_point(rect)
		var wet := wet_field.get_at_world(p)
		if wet > 0.15 and puddle.coverage_at_world(p, wet) > 0.25:
			return p
	return Vector2(-1.0, -1.0)


func _spawn(kind: int, p: Vector2, life: float) -> void:
	_pos.append(p)
	_age.append(0.0)
	_life.append(life)
	_kind.append(kind)
	_size.append(_rng.randf_range(0.9, 1.25) if kind == 1 else _rng.randf_range(1.0, 1.45))
	_spawned_total += 1


func _draw() -> void:
	for i in _age.size():
		var t := clampf(_age[i] / _life[i], 0.0, 1.0)
		var frame := mini(3, int(t * 4.0))
		if _kind[i] == 0:
			var s := _size[i] * (0.8 + 0.55 * t)
			var alpha := (1.0 - t) * 0.78
			var fw := SPLASH_FRAME.x
			var fh := SPLASH_FRAME.y
			var rect := Rect2((_pos[i] - Vector2(fw, fh) * s * 0.5).round(),
					Vector2(fw, fh) * s)
			draw_texture_rect_region(_splash_tex, rect,
					Rect2(frame * fw, 0, fw, fh), Color(0.84, 0.93, 1.0, alpha))
		else:
			var s := _size[i] * (0.78 + 0.42 * t)  # 0.6s 内约 1.2×
			var alpha := (1.0 - t) * 0.80
			var fw := RIPPLE_FRAME.x
			var fh := RIPPLE_FRAME.y
			var rect := Rect2((_pos[i] - Vector2(fw, fh) * s * 0.5).round(),
					Vector2(fw, fh) * s)
			draw_texture_rect_region(_ripple_tex, rect,
					Rect2(frame * fw, 0, fw, fh), Color(0.72, 0.90, 0.96, alpha))


func _make_splash_atlas() -> ImageTexture:
	var atlas := Image.create(64, 12, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	var col := Color(0.90, 0.96, 1.0, 1.0)
	var dim := Color(0.75, 0.86, 0.94, 0.7)
	for frame in 4:
		var ox := frame * 16
		var cx := ox + 8
		var cy := 7
		if frame == 0:
			for x in [-2, 0, 2]:
				atlas.set_pixel(cx + x, cy - 3, col)
				atlas.set_pixel(cx + x, cy - 2, col)
			atlas.set_pixel(cx - 3, cy, dim)
			atlas.set_pixel(cx + 3, cy, dim)
		elif frame == 1:
			for x in range(-3, 4):
				atlas.set_pixel(cx + x, cy - 1, dim if absi(x) > 1 else col)
			atlas.set_pixel(cx - 4, cy, dim)
			atlas.set_pixel(cx + 4, cy, dim)
			atlas.set_pixel(cx, cy - 4, col)
		elif frame == 2:
			_ellipse_ring(atlas, cx, cy, 3.5, 2.0, 0.55, dim)
			atlas.set_pixel(cx, cy - 4, dim)
		else:
			_ellipse_ring(atlas, cx, cy, 5.0, 2.8, 0.45, Color(0.75, 0.86, 0.94, 0.45))
	return ImageTexture.create_from_image(atlas)


func _make_ripple_atlas() -> ImageTexture:
	var atlas := Image.create(112, 20, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 0))
	var col := Color(0.76, 0.90, 0.95, 0.95)
	var dim := Color(0.62, 0.82, 0.88, 0.55)
	for frame in 4:
		var ox := frame * 28
		var cx := ox + 14
		var cy := 10
		var rx := 5.0 + frame * 2.0
		var ry := 3.0 + frame * 1.1
		_ellipse_ring(atlas, cx, cy, rx, ry, 0.34, col)
		_ellipse_ring(atlas, cx, cy, rx + 2.0, ry + 1.2, 0.30, dim)
		atlas.set_pixel(cx - 1, cy - int(ry) - 1, dim)
	return ImageTexture.create_from_image(atlas)


func _ellipse_ring(img: Image, cx: int, cy: int, rx: float, ry: float,
		thickness: float, col: Color) -> void:
	var x0 := int(floor(cx - rx - 1.0))
	var x1 := int(ceil(cx + rx + 1.0))
	var y0 := int(floor(cy - ry - 1.0))
	var y1 := int(ceil(cy + ry + 1.0))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
				continue
			var nx := (x + 0.5 - cx) / rx
			var ny := (y + 0.5 - cy) / ry
			var d := sqrt(nx * nx + ny * ny)
			if absf(d - 1.0) <= thickness * 0.5:
				img.set_pixel(x, y, col)


func get_effect_count() -> int:
	return _age.size()


func get_spawned_total() -> int:
	return _spawned_total


func debug_all_inside(rect: Rect2) -> bool:
	for p in _pos:
		if not rect.has_point(p):
			return false
	return true


func set_enabled(value: bool) -> void:
	enabled = value
	visible = value
	if not value:
		_reset_effects()


func reset() -> void:
	_reset_effects()
	_spawned_total = 0
	_splash_acc = 0.0
	_ripple_acc = 0.0


func _reset_effects() -> void:
	_pos.clear()
	_age.clear()
	_life.clear()
	_kind.clear()
	_size.clear()
	queue_redraw()
