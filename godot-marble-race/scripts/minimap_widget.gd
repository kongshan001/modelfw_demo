class_name RaceMiniMap
extends Control

# 赛道小地图：整条中心线在 XZ 平面的俯视投影 + 检查点 + 四颗弹珠。
# 性能：路径/检查点只画一次（MiniMapPath）；弹珠标记是 4 个 TextureRect，
# 每次只改位置/颜色，不重建 CanvasItem 绘制命令（1080p 下避免 20ms 级抖动）。

const BG := Color(0.035, 0.025, 0.065, 0.78)
const PATH := Color(0.72, 0.64, 0.52, 0.84)
const TEAL := Color(0.27, 0.84, 0.75)
const GOLD := Color(1.0, 0.78, 0.34)

var _path_view: MiniMapPath
var _dots: Array[TextureRect] = []
var _bounds := Rect2()

func _ready() -> void:
	custom_minimum_size = Vector2(188, 118)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_path_view = MiniMapPath.new()
	_path_view.name = "Path"
	_path_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_path_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_path_view)
	for i in 4:
		var dot := TextureRect.new()
		dot.name = "Dot%d" % i
		dot.texture = TexKit.radial()
		dot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		dot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.visible = false
		add_child(dot)
		_dots.append(dot)

func set_track(points: PackedVector2Array, cps: PackedVector2Array, finish: Vector2) -> void:
	_bounds = _compute_bounds(points)
	_path_view.set_data(points, cps, finish, _bounds)

func set_markers(rows: Array[Dictionary]) -> void:
	for i in _dots.size():
		var dot := _dots[i]
		if i >= rows.size():
			dot.visible = false
			continue
		var row: Dictionary = rows[i]
		var player := bool(row.get("player", false))
		var dot_size := 14.0 if player else 8.5
		dot.visible = true
		dot.size = Vector2(dot_size, dot_size)
		dot.modulate = row.get("color", GOLD)
		var mapped := _map(row.get("map", Vector2.ZERO))
		dot.position = mapped - Vector2(dot_size, dot_size) * 0.5
		dot.z_index = 2 if player else 1

func _map(p: Vector2) -> Vector2:
	var pad := 10.0
	var area := Rect2(pad, pad, size.x - pad * 2.0, size.y - pad * 2.0)
	if _bounds.size.x < 0.001 or _bounds.size.y < 0.001:
		return area.get_center()
	var scale := minf(area.size.x / _bounds.size.x, area.size.y / _bounds.size.y)
	var offset := area.get_center() - _bounds.get_center() * scale
	return p * scale + offset

func _compute_bounds(points: PackedVector2Array) -> Rect2:
	if points.is_empty():
		return Rect2(Vector2.ZERO, Vector2.ONE)
	var lo := points[0]
	var hi := points[0]
	for p in points:
		lo.x = minf(lo.x, p.x)
		lo.y = minf(lo.y, p.y)
		hi.x = maxf(hi.x, p.x)
		hi.y = maxf(hi.y, p.y)
	return Rect2(lo, hi - lo)

class MiniMapPath extends Control:
	const BG := Color(0.035, 0.025, 0.065, 0.78)
	const PATH := Color(0.72, 0.64, 0.52, 0.84)
	const TEAL := Color(0.27, 0.84, 0.75)
	const GOLD := Color(1.0, 0.78, 0.34)
	var path_points := PackedVector2Array()
	var checkpoint_points := PackedVector2Array()
	var finish_point := Vector2.ZERO
	var bounds := Rect2()

	func set_data(points: PackedVector2Array, cps: PackedVector2Array, finish: Vector2, track_bounds: Rect2) -> void:
		path_points = points
		checkpoint_points = cps
		finish_point = finish
		bounds = track_bounds
		queue_redraw()

	func _map(p: Vector2) -> Vector2:
		var pad := 10.0
		var area := Rect2(pad, pad, size.x - pad * 2.0, size.y - pad * 2.0)
		if bounds.size.x < 0.001 or bounds.size.y < 0.001:
			return area.get_center()
		var scale := minf(area.size.x / bounds.size.x, area.size.y / bounds.size.y)
		var offset := area.get_center() - bounds.get_center() * scale
		return p * scale + offset

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), BG, true)
		if path_points.size() < 2:
			return
		var mapped := PackedVector2Array()
		for p in path_points:
			mapped.append(_map(p))
		draw_polyline(mapped, PATH, 2.2, false)
		for cp in checkpoint_points:
			draw_circle(_map(cp), 3.2, TEAL)
		draw_rect(Rect2(_map(finish_point) - Vector2(3, 3), Vector2(6, 6)), GOLD, true)
